/**
 * Update live matches from all tracked leagues to Firestore
 * Runs every minute during typical match hours (12 PM - 11 PM UTC)
 */

import * as admin from "firebase-admin";
import {getMultipleLeaguesLiveMatches, getFixtureById} from "./apiFootball";
import {LEAGUE_IDS, TRACKED_LEAGUES, MATCH_HOURS_UTC} from "./constants";
import {APIFootballFixture, MatchData} from "./types";
import {parseMatchEvents, saveMatchEvents} from "./parseEvents";
import {sendEventNotifications} from "./sendNotifications";

/**
 * Convert API-Football fixture to Firestore MatchData
 */
function convertToMatchData(fixture: APIFootballFixture): MatchData {
  const matchData: MatchData = {
    id: fixture.fixture.id,
    fixtureId: fixture.fixture.id,
    timestamp: fixture.fixture.timestamp,
    date: fixture.fixture.date,
    
    // Fixture details
    status: fixture.fixture.status.short,
    statusLong: fixture.fixture.status.long,
    elapsed: fixture.fixture.status.elapsed,
    
    // Teams
    homeTeamId: fixture.teams.home.id,
    homeTeamName: fixture.teams.home.name,
    homeTeamLogo: fixture.teams.home.logo,
    awayTeamId: fixture.teams.away.id,
    awayTeamName: fixture.teams.away.name,
    awayTeamLogo: fixture.teams.away.logo,
    
    // Score
    homeGoals: fixture.goals.home,
    awayGoals: fixture.goals.away,
    
    // League
    leagueId: fixture.league.id,
    leagueName: fixture.league.name,
    season: fixture.league.season,
    round: fixture.league.round, // Gameweek info
    
    // Venue
    venueName: fixture.fixture.venue.name,
    venueCity: fixture.fixture.venue.city,
    
    // Timestamps
    lastUpdated: Date.now(),
  };

  // Only include events if they exist
  if (fixture.events && fixture.events.length > 0) {
    matchData.events = fixture.events.map((event) => ({
      time: event.time.elapsed,
      teamId: event.team.id,
      teamName: event.team.name,
      player: event.player.name,
      type: event.type,
      detail: event.detail,
    }));
  }

  return matchData;
}

/**
 * Check main matches collection for stuck "live" matches and update them
 */
async function checkStuckLiveMatches(db: admin.firestore.Firestore): Promise<void> {
  console.log("🔍 Checking for stuck live matches in main collection...");
  
  // Get matches with live statuses from the last 6 hours
  const sixHoursAgo = Date.now() - (6 * 60 * 60 * 1000);
  const liveStatuses = ["1H", "HT", "2H", "ET", "BT", "P", "LIVE"];
  
  // Query without time filter to avoid composite index requirement
  const allStuckMatches = await db.collection("matches")
    .where("status", "in", liveStatuses)
    .get();
  
  // Filter by time in code
  const stuckMatches = {
    empty: allStuckMatches.empty,
    docs: allStuckMatches.docs.filter(doc => doc.data().lastUpdated > sixHoursAgo)
  };
  
  if (stuckMatches.empty) {
    console.log("  ✓ No stuck live matches found");
    return;
  }
  
  if (stuckMatches.docs.length === 0) {
    console.log(`  ✓ No recently updated stuck matches (found ${allStuckMatches.size} old ones, ignoring)`);
    return;
  }
  
  console.log(`  📌 Found ${stuckMatches.docs.length} potentially stuck matches (from ${allStuckMatches.size} total), verifying...`);
  
  let updated = 0;
  let failed = 0;
  
  for (const doc of stuckMatches.docs) {
    const matchId = parseInt(doc.id, 10);
    
    try {
      // Fetch current status from API
      const fixture = await getFixtureById(matchId);
      
      if (!fixture) {
        console.warn(`    ⚠️ Could not fetch match ${matchId} from API`);
        
        // If match is at 90'+ and we can't reach API, assume it's finished
        const dbData = doc.data();
        if (dbData.elapsed && dbData.elapsed >= 90) {
          console.log(`    💡 Match at ${dbData.elapsed}', assuming FT`);
          await db.collection("matches").doc(doc.id).update({
            status: "FT",
            statusLong: "Match Finished",
            lastUpdated: Date.now(),
          });
          updated++;
          continue;
        }
        
        failed++;
        continue;
      }
      
      const currentStatus = fixture.fixture.status.short;
      const dbStatus = doc.data().status;
      
      // Only update if status has changed
      if (currentStatus !== dbStatus) {
        const matchData = convertToMatchData(fixture);
        
        await db.collection("matches").doc(doc.id).set(matchData, {merge: true});
        
        console.log(`    ✅ Updated match ${matchId}: ${dbStatus} → ${currentStatus}`);
        updated++;
        
        // If match finished, remove from liveMatches too
        if (!liveStatuses.includes(currentStatus)) {
          const liveMatchDoc = db.collection("liveMatches").doc(doc.id);
          const liveMatchExists = (await liveMatchDoc.get()).exists;
          if (liveMatchExists) {
            await liveMatchDoc.delete();
            console.log(`    🗑️ Removed match ${matchId} from liveMatches`);
          }
        }
      }
      
      // Small delay to avoid rate limiting
      await new Promise((resolve) => setTimeout(resolve, 200));
      
    } catch (error) {
      console.error(`    ❌ Failed to check match ${matchId}:`, error);
      failed++;
    }
  }
  
  console.log(`  ✅ Stuck match check complete: ${updated} updated, ${failed} failed`);
}

/**
 * Update live matches in Firestore
 * @param forceRun - If true, bypasses match hours check (for manual triggers)
 */
export async function updateLiveMatches(forceRun: boolean = false): Promise<void> {
  console.log("🔴 Checking for live matches across all tracked leagues...");
  
  // Skip if outside match hours to save API quota (unless forced)
  if (!forceRun && !isWithinMatchHours()) {
    console.log("⏰ Outside match hours, skipping live sync");
    return;
  }
  
  if (forceRun && !isWithinMatchHours()) {
    console.log("⚠️ Outside match hours but running anyway (manual trigger)");
  }
  
  const startTime = Date.now();
  const db = admin.firestore();
  
  try {
    // STEP 1: Check for stuck live matches first
    await checkStuckLiveMatches(db);
    
    // STEP 2: Fetch currently live matches from all tracked leagues
    const liveFixtures = await getMultipleLeaguesLiveMatches(LEAGUE_IDS);
    
    if (liveFixtures.length === 0) {
      console.log("📭 No live matches at the moment");
      
      // Clear the liveMatches collection if empty
      const liveMatchesSnapshot = await db.collection("liveMatches").get();
      
      if (!liveMatchesSnapshot.empty) {
        console.log("🗑️ Clearing old live matches...");
        const batch = db.batch();
        liveMatchesSnapshot.docs.forEach((doc) => {
          batch.delete(doc.ref);
        });
        await batch.commit();
      }
      
      // Update metadata
      await db.collection("metadata").doc("syncStatus").set({
        lastLiveSync: Date.now(),
      }, {merge: true});
      
      return;
    }
    
    console.log(`📊 Live matches by league:`);
    TRACKED_LEAGUES.forEach((league) => {
      const count = liveFixtures.filter((f) => f.league.id === league.id).length;
      if (count > 0) {
        console.log(`  - ${league.name}: ${count} live matches`);
      }
    });
    
    // Get current live match IDs from API
    const currentLiveMatchIds = new Set(liveFixtures.map((f) => f.fixture.id.toString()));
    
    // Get all matches currently in liveMatches collection
    const liveMatchesSnapshot = await db.collection("liveMatches").get();
    const existingLiveMatchIds = new Set(liveMatchesSnapshot.docs.map((doc) => doc.id));
    
    // Find matches that are no longer live (in DB but not in API response)
    const finishedMatchIds = Array.from(existingLiveMatchIds).filter(
      (id) => !currentLiveMatchIds.has(id)
    );
    
    if (finishedMatchIds.length > 0) {
      console.log(`🏁 ${finishedMatchIds.length} matches finished, fetching final status...`);
      
      // Fetch final status for each finished match and update main collection
      for (const matchIdStr of finishedMatchIds) {
        const matchId = parseInt(matchIdStr, 10);
        
        try {
          // Fetch the final match data from API
          const finishedFixture = await getFixtureById(matchId);
          
          if (finishedFixture) {
            const finalMatchData = convertToMatchData(finishedFixture);
            
            // Update main matches collection with final status (use set with merge to handle missing docs)
            await db.collection("matches").doc(matchIdStr).set({
              status: finalMatchData.status,
              statusLong: finalMatchData.statusLong,
              elapsed: finalMatchData.elapsed,
              homeGoals: finalMatchData.homeGoals,
              awayGoals: finalMatchData.awayGoals,
              lastUpdated: Date.now(),
            }, {merge: true});
            
            console.log(`  ✅ Updated match ${matchId} to status: ${finalMatchData.status}`);
          } else {
            console.warn(`  ⚠️ Could not fetch final status for match ${matchId}`);
          }
          
          // Remove from liveMatches
          await db.collection("liveMatches").doc(matchIdStr).delete();
          
        } catch (error) {
          console.error(`  ❌ Failed to update finished match ${matchId}:`, error);
          // Still try to remove from liveMatches even if update failed
          await db.collection("liveMatches").doc(matchIdStr).delete();
        }
      }
      
      console.log(`✅ Finished processing ${finishedMatchIds.length} completed matches`);
    }
    
    // Now update currently live matches
    const batch = db.batch();
    
    console.log(`⚽ Updating ${liveFixtures.length} live matches...`);
    
    for (const fixture of liveFixtures) {
      const matchData = convertToMatchData(fixture);
      const matchId = fixture.fixture.id.toString();
      
      // Update liveMatches collection (real-time data)
      const liveMatchRef = db.collection("liveMatches").doc(matchId);
      batch.set(liveMatchRef, matchData);
      
      // Also update the main matches collection
      const matchRef = db.collection("matches").doc(matchId);
      batch.set(matchRef, matchData, {merge: true});
    }
    
    await batch.commit();
    
    // Parse and save match events for each live fixture
    console.log("🎯 Parsing match events from live fixtures...");
    let totalEvents = 0;
    let newEventsCount = 0;
    let notificationsSent = 0;
    
    for (const fixture of liveFixtures) {
      const events = await parseMatchEvents(fixture);
      if (events.length > 0) {
        totalEvents += events.length;
        
        // Save events to Firestore - returns only NEW events
        const newEvents = await saveMatchEvents(events);
        newEventsCount += newEvents.length;
        
        // Send FCM push notifications ONLY for new events
        for (const event of newEvents) {
          try {
            await sendEventNotifications(event);
            notificationsSent++;
          } catch (error) {
            console.error(`❌ Failed to send notifications for event ${event.id}:`, error);
          }
        }
      }
    }
    
    console.log(`✅ Processed ${totalEvents} total events, ${newEventsCount} new, sent ${notificationsSent} notification batches`);
    
    // Fetch and save statistics for live matches
    console.log("📊 Fetching statistics for live matches...");
    
    // Get API key from Firestore config
    const configDoc = await db.collection("config").doc("apiKeys").get();
    const apiKey = configDoc.data()?.apiFootballKey;
    let statsUpdated = 0;
    
    if (apiKey) {
      const axios = require("axios");
      
      for (const fixture of liveFixtures) {
        const matchId = fixture.fixture.id;
        
        try {
          // Fetch statistics from API
          const response = await axios.get("https://v3.football.api-sports.io/fixtures/statistics", {
            params: {fixture: matchId},
            headers: {
              "x-apisports-key": apiKey,
              "x-rapidapi-host": "v3.football.api-sports.io",
            },
          });
          
          if (response.data?.response?.length >= 2) {
            const homeStats = response.data.response[0];
            const awayStats = response.data.response[1];
            
            // Parse stats to Firestore format
            const parseStats = (stats: any) => {
              const obj: {[key: string]: any} = {};
              stats.statistics.forEach((stat: any) => {
                const key = stat.type.toLowerCase().replace(/\s+/g, "_");
                obj[key] = stat.value;
              });
              return obj;
            };
            
            const firestoreStats = {
              matchId: matchId,
              homeTeam: {
                id: homeStats.team.id,
                name: homeStats.team.name,
                logo: homeStats.team.logo,
                stats: parseStats(homeStats),
              },
              awayTeam: {
                id: awayStats.team.id,
                name: awayStats.team.name,
                logo: awayStats.team.logo,
                stats: parseStats(awayStats),
              },
              lastUpdated: Date.now(),
            };
            
            // Save to matchStatistics collection
            await db.collection("matchStatistics").doc(`${matchId}`).set(firestoreStats);
            statsUpdated++;
          }
        } catch (error) {
          // Log but don't fail - stats are nice to have but not critical
          console.error(`⚠️ Failed to fetch stats for match ${matchId}:`, error);
        }
        
        // Small delay to avoid rate limiting
        await new Promise((resolve) => setTimeout(resolve, 100));
      }
      
      console.log(`✅ Updated statistics for ${statsUpdated}/${liveFixtures.length} live matches`);
    } else {
      console.warn("⚠️ No API key found, skipping statistics fetch");
    }
    
    // Update metadata
    await db.collection("metadata").doc("syncStatus").set({
      lastLiveSync: Date.now(),
    }, {merge: true});
    
    const duration = ((Date.now() - startTime) / 1000).toFixed(2);
    console.log(`✅ Live matches updated: ${liveFixtures.length} matches in ${duration}s`);
  } catch (error) {
    console.error("❌ Live match update failed:", error);
    
    // Log error to metadata
    await db.collection("metadata").doc("syncStatus").set({
      lastError: error instanceof Error ? error.message : "Unknown error",
      lastLiveSync: Date.now(),
    }, {merge: true});
    
    throw error;
  }
}

/**
 * Check if current time is within match hours
 * This helps save API quota by not running during off-hours
 */
export function isWithinMatchHours(): boolean {
  const now = new Date();
  const hour = now.getUTCHours();
  
  // Match hours defined in constants (12 PM - 1 AM UTC)
  // Handle wrap-around at midnight
  if (MATCH_HOURS_UTC.end < MATCH_HOURS_UTC.start) {
    // Wrap-around case: e.g., 12 PM - 1 AM
    return hour >= MATCH_HOURS_UTC.start || hour < MATCH_HOURS_UTC.end;
  } else {
    // Normal case: e.g., 12 PM - 11 PM
    return hour >= MATCH_HOURS_UTC.start && hour < MATCH_HOURS_UTC.end;
  }
}

