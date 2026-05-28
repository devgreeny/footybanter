/**
 * Cleanup script to remove duplicate match events from Firestore
 * Run this once to fix existing duplicates in the database
 */

import * as admin from "firebase-admin";

interface MatchEvent {
  id: string;
  matchId: number;
  minute: number;
  eventType: string;
  player: string | null;
  assist: string | null;
  homeScore: number;
  awayScore: number;
  teamId: number | null;
  teamName: string | null;
}

/**
 * Check if player name is a placeholder
 */
function isPlaceholderName(name: string | null): boolean {
  if (!name) return true;
  const placeholders = ["Player", "Unknown", "N/A", ""];
  return placeholders.includes(name);
}

/**
 * Create a dedup key for an event
 */
function createDedupKey(event: MatchEvent): string {
  const minuteBucket = Math.floor(event.minute / 3) * 3;
  const scoreKey = `${event.homeScore}-${event.awayScore}`;
  const teamKey = event.teamId || "unknown";
  
  // For substitutions, include assist (player coming on)
  if (event.eventType === "substitution" && event.assist) {
    return `${event.matchId}_${event.eventType}_${teamKey}_${event.player}_${event.assist}_${minuteBucket}`;
  }
  
  return `${event.matchId}_${event.eventType}_${teamKey}_${scoreKey}_${minuteBucket}`;
}

/**
 * Clean up duplicate events for a specific match
 */
export async function cleanupMatchDuplicates(matchId: number): Promise<{deleted: number; kept: number}> {
  const db = admin.firestore();
  
  console.log(`🧹 Cleaning duplicates for match ${matchId}...`);
  
  const snapshot = await db.collection("matchEvents")
    .where("matchId", "==", matchId)
    .orderBy("minute")
    .get();
  
  if (snapshot.empty) {
    console.log("   No events found");
    return {deleted: 0, kept: 0};
  }
  
  console.log(`   Found ${snapshot.size} events`);
  
  // Group events by dedup key
  const eventGroups: Map<string, admin.firestore.QueryDocumentSnapshot[]> = new Map();
  
  for (const doc of snapshot.docs) {
    const event = doc.data() as MatchEvent;
    const key = createDedupKey(event);
    
    if (!eventGroups.has(key)) {
      eventGroups.set(key, []);
    }
    eventGroups.get(key)!.push(doc);
  }
  
  // For each group, keep the best one (prefer non-placeholder player names)
  const toDelete: string[] = [];
  let keptCount = 0;
  
  for (const [key, docs] of eventGroups) {
    if (docs.length === 1) {
      keptCount++;
      continue;
    }
    
    console.log(`   Found ${docs.length} duplicates for key: ${key}`);
    
    // Sort by quality: prefer events with real player names
    docs.sort((a, b) => {
      const eventA = a.data() as MatchEvent;
      const eventB = b.data() as MatchEvent;
      
      const hasPlayerA = !isPlaceholderName(eventA.player);
      const hasPlayerB = !isPlaceholderName(eventB.player);
      
      if (hasPlayerA && !hasPlayerB) return -1;
      if (!hasPlayerA && hasPlayerB) return 1;
      
      // If both have (or don't have) player names, prefer later minute (more accurate)
      return eventB.minute - eventA.minute;
    });
    
    // Keep the first (best) one, delete the rest
    keptCount++;
    for (let i = 1; i < docs.length; i++) {
      toDelete.push(docs[i].id);
      console.log(`   Marking for deletion: ${docs[i].id}`);
    }
  }
  
  // Delete duplicates in batches
  if (toDelete.length > 0) {
    const batch = db.batch();
    for (const docId of toDelete) {
      batch.delete(db.collection("matchEvents").doc(docId));
    }
    await batch.commit();
    console.log(`   ✅ Deleted ${toDelete.length} duplicates`);
  }
  
  return {deleted: toDelete.length, kept: keptCount};
}

/**
 * Clean up duplicates for all matches in the last N days
 */
export async function cleanupAllDuplicates(daysBack: number = 7): Promise<void> {
  const db = admin.firestore();
  
  const cutoffDate = new Date();
  cutoffDate.setDate(cutoffDate.getDate() - daysBack);
  const cutoffTimestamp = admin.firestore.Timestamp.fromDate(cutoffDate);
  
  console.log(`🧹 Cleaning duplicates for events since ${cutoffDate.toISOString()}...`);
  
  // Get unique match IDs from recent events
  const snapshot = await db.collection("matchEvents")
    .where("timestamp", ">=", cutoffTimestamp)
    .get();
  
  const matchIds = new Set<number>();
  for (const doc of snapshot.docs) {
    const event = doc.data() as MatchEvent;
    matchIds.add(event.matchId);
  }
  
  console.log(`📊 Found ${matchIds.size} matches to process`);
  
  let totalDeleted = 0;
  let totalKept = 0;
  
  for (const matchId of matchIds) {
    const result = await cleanupMatchDuplicates(matchId);
    totalDeleted += result.deleted;
    totalKept += result.kept;
  }
  
  console.log(`\n✅ Cleanup complete!`);
  console.log(`   Kept: ${totalKept} events`);
  console.log(`   Deleted: ${totalDeleted} duplicates`);
}

/**
 * Fix "Player" placeholder names by updating events with real player info
 */
export async function fixPlaceholderNames(matchId: number): Promise<number> {
  const db = admin.firestore();
  
  console.log(`🔧 Fixing placeholder names for match ${matchId}...`);
  
  const snapshot = await db.collection("matchEvents")
    .where("matchId", "==", matchId)
    .where("player", "==", "Player")
    .get();
  
  if (snapshot.empty) {
    console.log("   No placeholder events found");
    return 0;
  }
  
  console.log(`   Found ${snapshot.size} events with placeholder names`);
  
  // For each placeholder event, check if there's a better version
  let fixedCount = 0;
  
  for (const doc of snapshot.docs) {
    const event = doc.data() as MatchEvent;
    const minuteBucket = Math.floor(event.minute / 3) * 3;
    
    // Look for a similar event with a real player name
    const betterEventSnapshot = await db.collection("matchEvents")
      .where("matchId", "==", matchId)
      .where("eventType", "==", event.eventType)
      .where("homeScore", "==", event.homeScore)
      .where("awayScore", "==", event.awayScore)
      .get();
    
    for (const betterDoc of betterEventSnapshot.docs) {
      if (betterDoc.id === doc.id) continue;
      
      const betterEvent = betterDoc.data() as MatchEvent;
      const betterMinuteBucket = Math.floor(betterEvent.minute / 3) * 3;
      
      // Check if it's the same event (same minute bucket) with a real player name
      if (betterMinuteBucket === minuteBucket && !isPlaceholderName(betterEvent.player)) {
        // Delete the placeholder event (keep the better one)
        await doc.ref.delete();
        console.log(`   Deleted placeholder event ${doc.id}, kept ${betterDoc.id}`);
        fixedCount++;
        break;
      }
    }
  }
  
  console.log(`   ✅ Fixed ${fixedCount} placeholder events`);
  return fixedCount;
}


