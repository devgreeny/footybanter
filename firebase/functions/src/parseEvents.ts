/**
 * Parse match events from API-Football fixtures
 * Creates MatchEvent documents in Firestore for timeline and banter triggers
 */

import * as admin from "firebase-admin";
import {APIFootballFixture, APIFootballEvent} from "./types";

export interface MatchEvent {
  id: string;
  matchId: number;
  timestamp: admin.firestore.Timestamp;
  minute: number;
  eventType: "goal" | "card" | "substitution" | "var_" | "finalWhistle";
  description: string;
  teamId: number | null;
  teamName: string | null;
  player: string | null;
  assist: string | null;
  homeScore: number;
  awayScore: number;
  detail: string | null;
  banterCount: number;
}

/**
 * Parse all events from a match fixture
 */
export async function parseMatchEvents(
  fixture: APIFootballFixture
): Promise<MatchEvent[]> {
  const events: MatchEvent[] = [];

  if (!fixture.events || fixture.events.length === 0) {
    return events;
  }

  console.log(`🔍 Parsing ${fixture.events.length} events for match ${fixture.fixture.id}`);

  // Track event index for unique IDs
  const eventCounts: {[key: string]: number} = {};

  for (const event of fixture.events) {
    const matchEvent = parseEvent(fixture, event, eventCounts);
    if (matchEvent) {
      events.push(matchEvent);
    }
  }

  // Add final whistle if match is finished
  if (fixture.fixture.status.short === "FT" && fixture.fixture.status.elapsed) {
    const finalWhistle = createFinalWhistleEvent(fixture);
    events.push(finalWhistle);
  }

  console.log(`✅ Parsed ${events.length} significant events`);
  return events;
}

/**
 * Check if player name is a valid name (not a placeholder)
 */
function isValidPlayerName(name: string | null | undefined): boolean {
  if (!name) return false;
  // API sometimes returns "Player" as a placeholder when player is unknown
  const invalidNames = ["Player", "Unknown", "N/A", ""];
  return !invalidNames.includes(name);
}

/**
 * Get player name or null if it's a placeholder
 */
function getPlayerName(name: string | null | undefined): string | null {
  return isValidPlayerName(name) ? name! : null;
}

/**
 * Parse a single event
 */
function parseEvent(
  fixture: APIFootballFixture,
  event: APIFootballEvent,
  eventCounts: {[key: string]: number}
): MatchEvent | null {
  // Determine event type
  let eventType: MatchEvent["eventType"] | null = null;
  let description = "";
  
  // Get clean player names (treat "Player" as null)
  const playerName = getPlayerName(event.player?.name);
  const assistName = getPlayerName(event.assist?.name);

  switch (event.type) {
    case "Goal":
      eventType = "goal";
      description = playerName ? `Goal by ${playerName}` : "Goal";
      if (assistName) {
        description += `, Assisted by ${assistName}`;
      }
      description += ` (${fixture.teams.home.name} ${fixture.goals.home} - ${fixture.goals.away} ${fixture.teams.away.name})`;
      break;

    case "Card":
      eventType = "card";
      description = playerName ? `${event.detail} for ${playerName}` : `${event.detail}`;
      break;

    case "subst":
      eventType = "substitution";
      description = playerName ? `Substitution: ${playerName}` : "Substitution";
      if (assistName) {
        description += ` → ${assistName}`;
      }
      break;

    case "Var":
      eventType = "var_";
      description = `VAR ${event.detail}`;
      if (playerName) {
        description += ` - ${playerName}`;
      }
      break;

    default:
      // Skip other event types (not significant for banter)
      return null;
  }

  if (!eventType) {
    return null;
  }

  // Generate unique ID using 3-minute bucket to handle duplicate API events
  // API sometimes sends the same goal at slightly different minutes (e.g., 14' and 15')
  // By using a 3-minute bucket, we group these together
  const minute = event.time.elapsed || 0;
  const minuteBucket = Math.floor(minute / 3) * 3;
  
  // Include team and score in the key to distinguish different goals in the same minute bucket
  const teamId = event.team?.id || 0;
  const scoreKey = `${fixture.goals.home || 0}-${fixture.goals.away || 0}`;
  const eventKey = `${eventType}_${minuteBucket}_${teamId}_${scoreKey}`;
  
  eventCounts[eventKey] = (eventCounts[eventKey] || 0) + 1;
  const eventId = `${fixture.fixture.id}_${eventKey}_${eventCounts[eventKey] - 1}`;

  // Create match event
  const matchEvent: MatchEvent = {
    id: eventId,
    matchId: fixture.fixture.id,
    timestamp: admin.firestore.Timestamp.now(),
    minute: event.time.elapsed || 0,
    eventType: eventType,
    description: description,
    teamId: event.team.id,
    teamName: event.team.name,
    player: playerName,
    assist: assistName,
    homeScore: fixture.goals.home || 0,
    awayScore: fixture.goals.away || 0,
    detail: event.detail || null,
    banterCount: 0,
  };

  return matchEvent;
}

/**
 * Create final whistle event
 */
function createFinalWhistleEvent(fixture: APIFootballFixture): MatchEvent {
  const elapsed = fixture.fixture.status.elapsed || 90;

  return {
    id: `${fixture.fixture.id}_finalWhistle_${elapsed}_0`,
    matchId: fixture.fixture.id,
    timestamp: admin.firestore.Timestamp.now(),
    minute: elapsed,
    eventType: "finalWhistle",
    description: `Full Time: ${fixture.teams.home.name} ${fixture.goals.home} - ${fixture.goals.away} ${fixture.teams.away.name}`,
    teamId: null,
    teamName: null,
    player: null,
    assist: null,
    homeScore: fixture.goals.home || 0,
    awayScore: fixture.goals.away || 0,
    detail: "Full Time",
    banterCount: 0,
  };
}

/**
 * Check if two events are likely duplicates (same goal reported at slightly different minutes)
 */
function areDuplicateEvents(event1: MatchEvent, event2: MatchEvent): boolean {
  // Must be same type
  if (event1.eventType !== event2.eventType) return false;
  
  // Must be same team
  if (event1.teamId !== event2.teamId) return false;
  
  // Must be same score (or at least close - one goal difference)
  const scoreDiff = Math.abs(event1.homeScore - event2.homeScore) + 
                    Math.abs(event1.awayScore - event2.awayScore);
  if (scoreDiff > 1) return false;
  
  // Minutes must be within 3 of each other
  if (Math.abs(event1.minute - event2.minute) > 3) return false;
  
  return true;
}

/**
 * Save events to Firestore (upsert - update if new event has better info)
 * Returns only the events that were actually NEW (for notification triggering)
 * 
 * Improved deduplication: checks for similar events within 3-minute window
 */
export async function saveMatchEvents(events: MatchEvent[]): Promise<MatchEvent[]> {
  if (events.length === 0) {
    return [];
  }

  console.log(`💾 Processing ${events.length} events...`);

  const db = admin.firestore();
  const newEvents: MatchEvent[] = [];
  let updatedCount = 0;
  let skippedDuplicates = 0;

  for (const event of events) {
    const eventRef = db.collection("matchEvents").doc(event.id);

    // Check if event with this exact ID already exists
    const existingDoc = await eventRef.get();
    
    if (existingDoc.exists) {
      const existing = existingDoc.data() as MatchEvent;
      
      // Update if new event has player info and old one doesn't
      const newHasPlayer = event.player && event.player !== "Player";
      const oldHasPlayer = existing.player && existing.player !== "Player";
      
      if (newHasPlayer && !oldHasPlayer) {
        // Update with better info, preserve banterCount
        await eventRef.update({
          player: event.player,
          assist: event.assist,
          description: event.description,
          timestamp: event.timestamp,
        });
        updatedCount++;
        console.log(`📝 Updated event ${event.id} with player info: ${event.player}`);
      }
      // Skip - this is an existing event, don't add to newEvents
      continue;
    }

    // Check if there's a similar event already in the database (different ID but same goal)
    // This handles the case where API sends same goal at minute 14 then 15
    const minMinute = event.minute - 3;
    const maxMinute = event.minute + 3;
    
    const similarEventsQuery = await db.collection("matchEvents")
      .where("matchId", "==", event.matchId)
      .where("eventType", "==", event.eventType)
      .where("minute", ">=", minMinute)
      .where("minute", "<=", maxMinute)
      .get();
    
    let foundDuplicate = false;
    for (const doc of similarEventsQuery.docs) {
      const existingEvent = doc.data() as MatchEvent;
      if (areDuplicateEvents(event, existingEvent)) {
        // Found a duplicate - update if this one has better player info
        const newHasPlayer = event.player && event.player !== "Player";
        const oldHasPlayer = existingEvent.player && existingEvent.player !== "Player";
        
        if (newHasPlayer && !oldHasPlayer) {
          await doc.ref.update({
            player: event.player,
            assist: event.assist,
            description: event.description,
          });
          updatedCount++;
          console.log(`📝 Updated similar event ${doc.id} with player info: ${event.player}`);
        }
        
        foundDuplicate = true;
        skippedDuplicates++;
        console.log(`⏭️ Skipping duplicate: ${event.eventType} at ${event.minute}' (existing at ${existingEvent.minute}')`);
        break;
      }
    }
    
    if (foundDuplicate) {
      continue;
    }

    // New event - save it and add to newEvents list
    await eventRef.set(event);
    newEvents.push(event);
    console.log(`🆕 New event: ${event.eventType} at ${event.minute}' - ${event.description}`);
  }

  console.log(`✅ ${newEvents.length} new, ${updatedCount} updated, ${skippedDuplicates} duplicates skipped`);
  return newEvents;
}

/**
 * Get newly created events (for triggering notifications)
 */
export async function getNewEvents(
  matchId: number,
  since: admin.firestore.Timestamp
): Promise<MatchEvent[]> {
  const db = admin.firestore();
  const snapshot = await db.collection("matchEvents")
    .where("matchId", "==", matchId)
    .where("timestamp", ">", since)
    .get();

  return snapshot.docs.map((doc) => doc.data() as MatchEvent);
}

/**
 * Clean up old events (optional - for maintenance)
 */
export async function cleanupOldEvents(daysOld: number = 30): Promise<void> {
  const cutoffDate = new Date();
  cutoffDate.setDate(cutoffDate.getDate() - daysOld);
  const cutoffTimestamp = admin.firestore.Timestamp.fromDate(cutoffDate);

  console.log(`🧹 Cleaning up events older than ${daysOld} days...`);

  const db = admin.firestore();
  const snapshot = await db.collection("matchEvents")
    .where("timestamp", "<", cutoffTimestamp)
    .limit(500)
    .get();

  if (snapshot.empty) {
    console.log("✅ No old events to clean up");
    return;
  }

  const batch = db.batch();
  snapshot.docs.forEach((doc) => {
    batch.delete(doc.ref);
  });

  await batch.commit();
  console.log(`✅ Deleted ${snapshot.size} old events`);
}

