/**
 * updateStandings.ts
 * 
 * Scheduled Cloud Function to update league standings weekly
 * and notify users of race changes (team entering/leaving title/relegation race)
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import axios from "axios";

const API_FOOTBALL_KEY = functions.config().apifootball?.key || process.env.API_FOOTBALL_KEY;
const API_FOOTBALL_BASE = "https://v3.football.api-sports.io";

interface StandingEntry {
  rank: number;
  team_id: number;
  team_name: string;
  points: number;
  played: number;
  goal_diff: number;
}

interface RaceData {
  title_race: number[];
  top_four_race: number[];
  middle_pack: number[];
  relegation_battle: number[];
}

interface LeagueStandingsData {
  league_id: number;
  league_name: string;
  season: number;
  standings: StandingEntry[];
  title_race: number[];
  top_four_race: number[];
  middle_pack: number[];
  relegation_battle: number[];
  last_updated: admin.firestore.Timestamp;
}

const LEAGUES = {
  "Premier League": 39,
  "La Liga": 140,
  "Serie A": 135,
  "Bundesliga": 78,
  "Ligue 1": 61,
  "Championship": 40,
};

const CURRENT_SEASON = 2025;

/**
 * Fetch standings from API-Football
 */
async function fetchStandingsFromAPI(leagueId: number): Promise<StandingEntry[]> {
  console.log(`📊 Fetching standings for league ${leagueId}...`);

  try {
    const response = await axios.get(`${API_FOOTBALL_BASE}/standings`, {
      headers: {
        "x-rapidapi-host": "v3.football.api-sports.io",
        "x-rapidapi-key": API_FOOTBALL_KEY,
      },
      params: {
        league: leagueId,
        season: CURRENT_SEASON,
      },
    });

    const standingsData = response.data?.response?.[0]?.league?.standings?.[0];

    if (!standingsData || standingsData.length === 0) {
      console.log(`⚠️ No standings data for league ${leagueId}`);
      return [];
    }

    const standings: StandingEntry[] = standingsData.map((team: any) => ({
      rank: team.rank,
      team_id: team.team.id,
      team_name: team.team.name,
      points: team.points,
      played: team.all.played,
      goal_diff: team.goalsDiff,
    }));

    console.log(`✅ Fetched ${standings.length} teams for league ${leagueId}`);
    return standings;
  } catch (error: any) {
    console.error(`❌ Error fetching standings for league ${leagueId}:`, error.message);
    throw error;
  }
}

/**
 * Identify teams in MUTUALLY EXCLUSIVE races using statistical distribution
 * 
 * Each team belongs to exactly ONE classification (no overlaps):
 * 
 * Priority hierarchy (highest to lowest):
 * 1. Title Race: points >= mean + stdev (elite) OR top 3 teams
 * 2. Top 4 Race: mean <= points < mean + stdev (competitive, not in title race)
 * 3. Middle of Pack: relegation_threshold < points < mean (safe, not competing)
 * 4. Relegation Battle: points <= mean - stdev OR bottom 3 OR danger zone
 * 
 * Special rules:
 * - Title race MUST include top 3 teams (even if large gap)
 * - Relegation battle MUST include bottom 3 teams
 * - Relegation battle includes teams within 3 points of 17th place (danger zone)
 * - Classifications are mutually exclusive: title race > top 4 > middle > relegation
 * 
 * Example: If mean ≈ 15, stdev ≈ 5
 * - Title Race: ≥20 points or top 3 (3-4 teams)
 * - Top 4 Race: 15-19 points, not in title race (4-5 teams)
 * - Middle of Pack: 10-14 points (6-8 teams)
 * - Relegation Battle: ≤10 points or bottom 3 or danger zone (5-7 teams)
 */
function identifyRaceTeams(standings: StandingEntry[]): RaceData {
  if (standings.length === 0) {
    return { title_race: [], top_four_race: [], middle_pack: [], relegation_battle: [] };
  }

  // Calculate statistics
  const pointsList = standings.map((team) => team.points);
  const mean = pointsList.reduce((sum, p) => sum + p, 0) / pointsList.length;

  // Standard deviation
  const variance = pointsList.reduce((sum, p) => sum + Math.pow(p - mean, 2), 0) / pointsList.length;
  const stddev = Math.sqrt(variance);

  // Define thresholds
  const titleThreshold = mean + stddev;
  const top4Threshold = mean;
  const relegationThreshold = mean - stddev;

  console.log(`   Statistics: mean=${mean.toFixed(1)}, stddev=${stddev.toFixed(1)}`);
  console.log(`   Thresholds: title=${titleThreshold.toFixed(1)}, top4=${top4Threshold.toFixed(1)}, relegation=${relegationThreshold.toFixed(1)}`);

  // Track assigned teams for mutual exclusivity
  const assignedTeamIds = new Set<number>();

  // 1. TITLE RACE (highest priority)
  const titleRaceTeams: number[] = [];
  // Add teams above title threshold
  for (const team of standings) {
    if (team.points >= titleThreshold) {
      titleRaceTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }
  // Ensure top 3 are always included
  for (const team of standings.slice(0, 3)) {
    if (!assignedTeamIds.has(team.team_id)) {
      titleRaceTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }

  // 4. RELEGATION BATTLE (process next to identify danger zone)
  const relegationTeams: number[] = [];
  // Add statistically poor teams
  for (const team of standings) {
    if (team.points <= relegationThreshold && !assignedTeamIds.has(team.team_id)) {
      relegationTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }
  // Ensure bottom 3 are always included
  for (const team of standings.slice(-3)) {
    if (!assignedTeamIds.has(team.team_id)) {
      relegationTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }
  // Add danger zone (within 3 points of 17th place)
  if (standings.length >= 4) {
    const safetyLinePosition = standings.length - 4; // 17th place
    const safetyLinePoints = standings[safetyLinePosition].points;
    const dangerZoneThreshold = safetyLinePoints + 3;

    for (const team of standings) {
      if (team.points <= dangerZoneThreshold && !assignedTeamIds.has(team.team_id)) {
        relegationTeams.push(team.team_id);
        assignedTeamIds.add(team.team_id);
      }
    }
  }

  // 2. TOP 4 RACE (not in title or relegation)
  const topFourRaceTeams: number[] = [];
  for (const team of standings) {
    if (
      team.points >= top4Threshold &&
      team.points < titleThreshold &&
      !assignedTeamIds.has(team.team_id)
    ) {
      topFourRaceTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }

  // 3. MIDDLE OF PACK (everyone else)
  const middlePackTeams: number[] = [];
  for (const team of standings) {
    if (!assignedTeamIds.has(team.team_id)) {
      middlePackTeams.push(team.team_id);
      assignedTeamIds.add(team.team_id);
    }
  }

  return {
    title_race: titleRaceTeams,
    top_four_race: topFourRaceTeams,
    middle_pack: middlePackTeams,
    relegation_battle: relegationTeams,
  };
}

/**
 * Compare race changes and return teams that entered/left races
 */
function detectRaceChanges(
  oldRaces: RaceData | null,
  newRaces: RaceData
): { entered: { [key: string]: number[] }; left: { [key: string]: number[] } } {
  if (!oldRaces) {
    return { entered: {}, left: {} };
  }

  const changes = {
    entered: {} as { [key: string]: number[] },
    left: {} as { [key: string]: number[] },
  };

  // Check each race type
  const raceTypes: (keyof RaceData)[] = ["title_race", "top_four_race", "relegation_battle"];

  for (const raceType of raceTypes) {
    const oldTeams = new Set(oldRaces[raceType]);
    const newTeams = new Set(newRaces[raceType]);

    // Teams that entered the race
    const entered = Array.from(newTeams).filter((teamId) => !oldTeams.has(teamId));
    if (entered.length > 0) {
      changes.entered[raceType] = entered;
    }

    // Teams that left the race
    const left = Array.from(oldTeams).filter((teamId) => !newTeams.has(teamId));
    if (left.length > 0) {
      changes.left[raceType] = left;
    }
  }

  return changes;
}

/**
 * Notify users about race changes for their teams
 */
async function notifyUsersOfRaceChanges(
  leagueName: string,
  leagueId: number,
  standings: StandingEntry[],
  changes: { entered: { [key: string]: number[] }; left: { [key: string]: number[] } }
): Promise<void> {
  console.log(`📢 Checking if users need race change notifications for ${leagueName}...`);

  const hasChanges =
    Object.keys(changes.entered).length > 0 || Object.keys(changes.left).length > 0;

  if (!hasChanges) {
    console.log(`   No race changes detected`);
    return;
  }

  console.log(`   Race changes detected:`, changes);

  // Get team map for display names
  const teamMap: { [key: number]: string } = {};
  standings.forEach((team) => {
    teamMap[team.team_id] = team.team_name;
  });

  // Fetch all users
  const db = admin.firestore();
  const usersSnapshot = await db.collection("users").get();

  let notificationCount = 0;

  for (const userDoc of usersSnapshot.docs) {
    const userData = userDoc.data();

    // Check if user has a team in this league that was affected
    const mainTeamId = userData.mainTeam?.id;

    if (!mainTeamId) continue;

    // Check if user's main team had a race change
    let raceChangeMessage = "";

    // Check entered races
    for (const [raceType, teamIds] of Object.entries(changes.entered)) {
      if (teamIds.includes(mainTeamId)) {
        const teamName = teamMap[mainTeamId];
        const raceDisplayName = raceType === "title_race" ? "title race" : 
          raceType === "top_four_race" ? "top 4 race" : "relegation battle";
        
        raceChangeMessage = `🚨 ${teamName} has entered the ${raceDisplayName}!`;
        break;
      }
    }

    // Check left races
    if (!raceChangeMessage) {
      for (const [raceType, teamIds] of Object.entries(changes.left)) {
        if (teamIds.includes(mainTeamId)) {
          const teamName = teamMap[mainTeamId];
          const raceDisplayName = raceType === "title_race" ? "title race" : 
            raceType === "top_four_race" ? "top 4 race" : "relegation battle";
          
          raceChangeMessage = `📉 ${teamName} has left the ${raceDisplayName}.`;
          break;
        }
      }
    }

    // Send notification if there's a message
    if (raceChangeMessage && userData.fcmToken) {
      try {
        await admin.messaging().send({
          token: userData.fcmToken,
          notification: {
            title: `${leagueName} Update`,
            body: raceChangeMessage,
          },
          data: {
            type: "race_change",
            league_id: leagueId.toString(),
            team_id: mainTeamId.toString(),
          },
        });

        notificationCount++;
        console.log(`   ✅ Sent race change notification to ${userData.username}`);
      } catch (error: any) {
        console.error(`   ❌ Failed to send notification to ${userData.username}:`, error.message);
      }
    }
  }

  console.log(`   📤 Sent ${notificationCount} race change notifications`);
}

/**
 * Update standings for a single league
 */
async function updateLeagueStandings(leagueName: string, leagueId: number): Promise<void> {
  console.log(`\n🔄 Updating standings for ${leagueName}...`);

  const db = admin.firestore();
  const standingsRef = db.collection("leagueStandings").doc(`league_${leagueId}`);

  try {
    // Fetch current standings from Firestore
    const currentDoc = await standingsRef.get();
    const currentData = currentDoc.exists ? (currentDoc.data() as LeagueStandingsData) : null;

    // Fetch new standings from API
    const newStandings = await fetchStandingsFromAPI(leagueId);

    if (newStandings.length === 0) {
      console.log(`⚠️ Skipping ${leagueName} - no standings data`);
      return;
    }

    // Identify races
    const newRaces = identifyRaceTeams(newStandings);

    // Detect changes
    const oldRaces = currentData
      ? {
          title_race: currentData.title_race,
          top_four_race: currentData.top_four_race,
          middle_pack: currentData.middle_pack || [],
          relegation_battle: currentData.relegation_battle,
        }
      : null;

    const changes = detectRaceChanges(oldRaces, newRaces);

    // Notify users of race changes
    await notifyUsersOfRaceChanges(leagueName, leagueId, newStandings, changes);

    // Save updated standings
    const standingsData: LeagueStandingsData = {
      league_id: leagueId,
      league_name: leagueName,
      season: CURRENT_SEASON,
      standings: newStandings,
      title_race: newRaces.title_race,
      top_four_race: newRaces.top_four_race,
      middle_pack: newRaces.middle_pack,
      relegation_battle: newRaces.relegation_battle,
      last_updated: admin.firestore.Timestamp.now(),
    };

    await standingsRef.set(standingsData);
    console.log(`✅ ${leagueName} standings updated`);
  } catch (error: any) {
    console.error(`❌ Error updating ${leagueName} standings:`, error.message);
    throw error;
  }
}

/**
 * Scheduled function to update all league standings (runs weekly)
 */
export const updateAllStandings = functions.pubsub
  .schedule("every sunday 00:00")
  .timeZone("UTC")
  .onRun(async (context) => {
    console.log("🏆 Starting weekly standings update...");

    const startTime = Date.now();
    let successCount = 0;
    let failureCount = 0;

    for (const [leagueName, leagueId] of Object.entries(LEAGUES)) {
      try {
        await updateLeagueStandings(leagueName, leagueId);
        successCount++;
      } catch (error) {
        console.error(`Failed to update ${leagueName}`);
        failureCount++;
      }
    }

    const duration = ((Date.now() - startTime) / 1000).toFixed(2);

    console.log("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━");
    console.log(`✅ Standings update complete in ${duration}s`);
    console.log(`   Success: ${successCount}/${Object.keys(LEAGUES).length}`);
    console.log(`   Failed: ${failureCount}/${Object.keys(LEAGUES).length}`);
    console.log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n");

    return null;
  });

/**
 * HTTP function to manually trigger standings update
 */
export const updateStandingsManual = functions.https.onRequest(async (req, res) => {
  console.log("🔧 Manual standings update triggered");

  try {
    const startTime = Date.now();
    let successCount = 0;
    let failureCount = 0;
    const results: { [key: string]: string } = {};

    for (const [leagueName, leagueId] of Object.entries(LEAGUES)) {
      try {
        await updateLeagueStandings(leagueName, leagueId);
        results[leagueName] = "✅ Success";
        successCount++;
      } catch (error: any) {
        results[leagueName] = `❌ Failed: ${error.message}`;
        failureCount++;
      }
    }

    const duration = ((Date.now() - startTime) / 1000).toFixed(2);

    res.status(200).json({
      success: true,
      duration: `${duration}s`,
      results,
      summary: {
        success: successCount,
        failed: failureCount,
        total: Object.keys(LEAGUES).length,
      },
    });
  } catch (error: any) {
    console.error("❌ Manual standings update failed:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

