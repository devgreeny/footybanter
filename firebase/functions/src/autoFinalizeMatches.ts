/**
 * Auto-finalize matches that should be finished
 * Runs as a backup safety net in case live updates miss a match
 * 
 * Typical match duration: 90 minutes + 15 min halftime + ~10 min stoppage = ~2 hours
 * We wait 5 hours to be absolutely safe
 */

import * as admin from "firebase-admin";
import {getFixtureById} from "./apiFootball";

/**
 * Check matches that started 5+ hours ago and are still marked as live
 * Force finalize them by fetching their actual status
 */
export async function autoFinalizeStaleMatches(): Promise<void> {
  console.log("⏰ Auto-finalizing stale live matches...");
  
  const db = admin.firestore();
  const fiveHoursAgo = Date.now() - (5 * 60 * 60 * 1000);
  const liveStatuses = ["1H", "HT", "2H", "ET", "BT", "P", "LIVE"];
  
  try {
    // Query matches with live status (no composite index needed)
    const matchesSnapshot = await db.collection("matches")
      .where("status", "in", liveStatuses)
      .get();
    
    if (matchesSnapshot.empty) {
      console.log("  ✓ No live matches to check");
      return;
    }
    
    // Filter by timestamp in code (to avoid complex index requirement)
    const staleMatches = matchesSnapshot.docs.filter(doc => {
      const data = doc.data();
      const matchStartTime = data.timestamp * 1000; // Convert to milliseconds
      return matchStartTime < fiveHoursAgo;
    });
    
    if (staleMatches.length === 0) {
      console.log(`  ✓ No stale matches (${matchesSnapshot.size} live matches are recent)`);
      return;
    }
    
    console.log(`  🚨 Found ${staleMatches.length} matches that started 5+ hours ago but still show as live!`);
    
    let finalized = 0;
    let failed = 0;
    
    for (const doc of staleMatches) {
      const data = doc.data();
      const matchId = parseInt(doc.id, 10);
      const matchStartTime = new Date(data.timestamp * 1000).toISOString();
      
      console.log(`  📌 Match ${matchId}: ${data.homeTeamName} vs ${data.awayTeamName}`);
      console.log(`     Started: ${matchStartTime}, Current status: ${data.status}`);
      
      try {
        // Fetch current status from API
        const fixture = await getFixtureById(matchId);
        
        if (!fixture) {
          console.log(`     ⚠️ Could not fetch from API`);
          failed++;
          continue;
        }
        
        const apiStatus = fixture.fixture.status.short;
        console.log(`     API says: ${apiStatus}`);
        
        // Update to correct status
        await db.collection("matches").doc(doc.id).set({
          status: apiStatus,
          statusLong: fixture.fixture.status.long,
          elapsed: fixture.fixture.status.elapsed,
          homeGoals: fixture.goals.home,
          awayGoals: fixture.goals.away,
          lastUpdated: Date.now(),
        }, {merge: true});
        
        // Remove from liveMatches if no longer live
        if (!liveStatuses.includes(apiStatus)) {
          const liveDoc = await db.collection("liveMatches").doc(doc.id).get();
          if (liveDoc.exists) {
            await db.collection("liveMatches").doc(doc.id).delete();
          }
        }
        
        console.log(`     ✅ Finalized: ${data.status} → ${apiStatus}`);
        finalized++;
        
        // Small delay to avoid rate limiting
        await new Promise(resolve => setTimeout(resolve, 500));
        
      } catch (error) {
        console.error(`     ❌ Failed to finalize:`, error);
        failed++;
      }
    }
    
    console.log(`  ✅ Auto-finalize complete: ${finalized} finalized, ${failed} failed`);
    
  } catch (error) {
    console.error("❌ Auto-finalize failed:", error);
    throw error;
  }
}

