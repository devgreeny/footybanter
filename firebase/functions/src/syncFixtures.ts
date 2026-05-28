/**
 * Sync all fixtures from tracked leagues (PL, FA Cup, League Cup, UCL) to Firestore
 * Runs once daily at 3 AM to update the full season schedule
 */

import * as admin from "firebase-admin";
import {getMultipleLeaguesFixtures} from "./apiFootball";
import {LEAGUE_IDS, TRACKED_LEAGUES} from "./constants";
import {APIFootballFixture, MatchData, SyncMetadata} from "./types";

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
    round: fixture.league.round,
    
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
 * Sync all fixtures to Firestore using batch writes
 */
export async function syncAllFixtures(): Promise<void> {
  console.log("🚀 Starting full fixture sync for all tracked leagues...");
  console.log(`📋 Tracking leagues: ${TRACKED_LEAGUES.map((l) => l.name).join(", ")}`);
  const startTime = Date.now();
  
  try {
    // Fetch all fixtures from multiple leagues
    const currentSeason = new Date().getFullYear();
    const fixtures = await getMultipleLeaguesFixtures(LEAGUE_IDS, currentSeason);
    
    if (fixtures.length === 0) {
      console.warn("⚠️ No fixtures returned from API");
      return;
    }
    
    console.log(`📊 Fetched fixtures by league:`);
    TRACKED_LEAGUES.forEach((league) => {
      const count = fixtures.filter((f) => f.league.id === league.id).length;
      console.log(`  - ${league.name}: ${count} fixtures`);
    });
    
    const db = admin.firestore();
    
    // Firestore batches support max 500 operations
    const batchSize = 500;
    const batches: admin.firestore.WriteBatch[] = [];
    let currentBatch = db.batch();
    let operationCount = 0;
    
    console.log(`📝 Writing ${fixtures.length} fixtures to Firestore...`);
    
    for (const fixture of fixtures) {
      const matchData = convertToMatchData(fixture);
      const matchRef = db.collection("matches").doc(fixture.fixture.id.toString());
      
      currentBatch.set(matchRef, matchData, {merge: true});
      operationCount++;
      
      // Create new batch when limit reached
      if (operationCount === batchSize) {
        batches.push(currentBatch);
        currentBatch = db.batch();
        operationCount = 0;
      }
    }
    
    // Add remaining operations
    if (operationCount > 0) {
      batches.push(currentBatch);
    }
    
    // Commit all batches
    console.log(`💾 Committing ${batches.length} batches...`);
    await Promise.all(batches.map((batch) => batch.commit()));
    
    // Update sync metadata
    const metadata: SyncMetadata = {
      lastFixtureSync: Date.now(),
      lastLiveSync: 0,
      currentSeason: 2025,
      totalMatches: fixtures.length,
      lastError: null,
    };
    
    await db.collection("metadata").doc("syncStatus").set(metadata, {merge: true});
    
    const duration = ((Date.now() - startTime) / 1000).toFixed(2);
    console.log(`✅ Fixture sync complete: ${fixtures.length} matches in ${duration}s`);
  } catch (error) {
    console.error("❌ Fixture sync failed:", error);
    
    // Log error to metadata
    const db = admin.firestore();
    await db.collection("metadata").doc("syncStatus").set({
      lastError: error instanceof Error ? error.message : "Unknown error",
      lastFixtureSync: Date.now(),
    }, {merge: true});
    
    throw error;
  }
}

