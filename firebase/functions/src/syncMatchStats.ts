/**
 * Fetch and store match statistics AND events for all matches
 * This is a one-time/manual operation to populate historical stats
 */

import * as admin from "firebase-admin";
import {parseMatchEvents, saveMatchEvents} from "./parseEvents";
import {APIFootballFixture} from "./types";

interface MatchStatistic {
  type: string;
  value: string | number | null;
}

interface TeamStatistics {
  team: {
    id: number;
    name: string;
    logo: string;
  };
  statistics: MatchStatistic[];
}

interface StatisticsResponse {
  response: TeamStatistics[];
}

/**
 * Fetch match statistics from API-Football
 */
async function fetchMatchStatistics(matchId: number, apiKey: string): Promise<StatisticsResponse | null> {
  const axios = require("axios");
  
  try {
    console.log(`📊 Fetching statistics for match ${matchId}...`);
    
    const response = await axios.get("https://v3.football.api-sports.io/fixtures/statistics", {
      params: {fixture: matchId},
      headers: {
        "x-apisports-key": apiKey,
        "x-rapidapi-host": "v3.football.api-sports.io",
      },
    });
    
    if (response.data && response.data.response) {
      return response.data;
    }
    
    return null;
  } catch (error) {
    console.error(`❌ Failed to fetch statistics for match ${matchId}:`, error);
    return null;
  }
}

/**
 * Convert API statistics to Firestore format
 */
function convertStatisticsToFirestore(matchId: number, statsResponse: StatisticsResponse): any {
  if (!statsResponse.response || statsResponse.response.length < 2) {
    return null;
  }
  
  const homeStats = statsResponse.response[0];
  const awayStats = statsResponse.response[1];
  
  // Convert statistics array to key-value object
  const parseStats = (stats: MatchStatistic[]) => {
    const obj: {[key: string]: string | number | null} = {};
    stats.forEach((stat) => {
      // Clean up the key (remove spaces, lowercase)
      const key = stat.type.toLowerCase().replace(/\s+/g, "_");
      obj[key] = stat.value;
    });
    return obj;
  };
  
  return {
    matchId: matchId,
    homeTeam: {
      id: homeStats.team.id,
      name: homeStats.team.name,
      logo: homeStats.team.logo,
      stats: parseStats(homeStats.statistics),
    },
    awayTeam: {
      id: awayStats.team.id,
      name: awayStats.team.name,
      logo: awayStats.team.logo,
      stats: parseStats(awayStats.statistics),
    },
    lastUpdated: Date.now(),
  };
}

/**
 * Fetch match fixture details from API-Football
 */
async function fetchMatchFixture(matchId: number, apiKey: string): Promise<APIFootballFixture | null> {
  const axios = require("axios");
  
  try {
    const response = await axios.get("https://v3.football.api-sports.io/fixtures", {
      params: {id: matchId},
      headers: {
        "x-apisports-key": apiKey,
        "x-rapidapi-host": "v3.football.api-sports.io",
      },
    });
    
    if (response.data && response.data.response && response.data.response.length > 0) {
      return response.data.response[0];
    }
    
    return null;
  } catch (error) {
    console.error(`❌ Failed to fetch fixture for match ${matchId}:`, error);
    return null;
  }
}

/**
 * Sync statistics AND events for all finished matches this season
 */
export async function syncAllMatchStatsAndEvents(): Promise<void> {
  console.log("📊 Starting bulk statistics AND events sync...");
  
  const db = admin.firestore();
  
  // Get API key from Firestore config
  const configDoc = await db.collection("config").doc("apiKeys").get();
  const apiKey = configDoc.data()?.apiFootballKey;
  
  if (!apiKey) {
    console.error("❌ No API key found in config");
    return;
  }
  
  try {
    // Get all finished matches from this season
    const matchesSnapshot = await db.collection("matches")
      .where("season", "==", 2025)
      .where("status", "==", "FT")
      .get();
    
    console.log(`📊 Found ${matchesSnapshot.size} finished matches to process`);
    
    let processed = 0;
    let statsSuccess = 0;
    let eventsSuccess = 0;
    let skipped = 0;
    let failed = 0;
    
    for (const doc of matchesSnapshot.docs) {
      const matchId = doc.data().id || parseInt(doc.id);
      processed++;
      
      // Check if stats already exist
      const existingStats = await db.collection("matchStatistics").doc(`${matchId}`).get();
      const statsExist = existingStats.exists;
      
      // Check if events already exist
      const existingEvents = await db.collection("matchEvents")
        .where("matchId", "==", matchId)
        .limit(1)
        .get();
      const eventsExist = !existingEvents.empty;
      
      if (statsExist && eventsExist) {
        console.log(`⏭️  Data already exists for match ${matchId} (${processed}/${matchesSnapshot.size})`);
        skipped++;
        continue;
      }
      
      // Fetch full fixture data (includes stats and events)
      const fixture = await fetchMatchFixture(matchId, apiKey);
      
      if (!fixture) {
        console.log(`⚠️  No fixture data available for match ${matchId}`);
        failed++;
        continue;
      }
      
      // Sync statistics if not exist
      if (!statsExist) {
        const statsResponse = await fetchMatchStatistics(matchId, apiKey);
        if (statsResponse && statsResponse.response && statsResponse.response.length > 0) {
          const firestoreStats = convertStatisticsToFirestore(matchId, statsResponse);
          if (firestoreStats) {
            await db.collection("matchStatistics").doc(`${matchId}`).set(firestoreStats);
            console.log(`✅ Saved statistics for match ${matchId}`);
            statsSuccess++;
          }
        }
      }
      
      // Sync events if not exist
      if (!eventsExist && fixture.events && fixture.events.length > 0) {
        const events = await parseMatchEvents(fixture);
        if (events.length > 0) {
          await saveMatchEvents(events);
          console.log(`✅ Saved ${events.length} events for match ${matchId}`);
          eventsSuccess++;
        }
      }
      
      console.log(`   Progress: ${processed}/${matchesSnapshot.size}`);
      
      // Rate limiting: wait 250ms between requests (max ~240 requests/minute)
      await new Promise((resolve) => setTimeout(resolve, 250));
    }
    
    console.log(`
✅ Bulk sync complete!
   Processed: ${processed}
   Stats Saved: ${statsSuccess}
   Events Saved: ${eventsSuccess}
   Skipped: ${skipped}
   Failed: ${failed}
`);
    
  } catch (error) {
    console.error("❌ Bulk sync failed:", error);
    throw error;
  }
}

/**
 * Legacy function - kept for backwards compatibility
 */
export async function syncAllMatchStats(): Promise<void> {
  return syncAllMatchStatsAndEvents();
}

/**
 * Sync statistics for a specific match
 */
export async function syncMatchStats(matchId: number): Promise<void> {
  console.log(`📊 Syncing statistics for match ${matchId}...`);
  
  const db = admin.firestore();
  
  // Get API key
  const configDoc = await db.collection("config").doc("apiKeys").get();
  const apiKey = configDoc.data()?.apiFootballKey;
  
  if (!apiKey) {
    console.error("❌ No API key found");
    return;
  }
  
  try {
    // Fetch statistics from API
    const statsResponse = await fetchMatchStatistics(matchId, apiKey);
    
    if (!statsResponse || !statsResponse.response || statsResponse.response.length === 0) {
      console.log(`⚠️  No statistics available for match ${matchId}`);
      return;
    }
    
    // Convert and save to Firestore
    const firestoreStats = convertStatisticsToFirestore(matchId, statsResponse);
    
    if (firestoreStats) {
      await db.collection("matchStatistics").doc(`${matchId}`).set(firestoreStats);
      console.log(`✅ Saved statistics for match ${matchId}`);
    }
  } catch (error) {
    console.error(`❌ Failed to sync stats for match ${matchId}:`, error);
    throw error;
  }
}

