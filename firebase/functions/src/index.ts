/**
 * Firebase Cloud Functions for Banter
 * Centralized API-Football data sync to Firestore
 * 
 * v1.1.0 - Fixed notification batching issue (only send for new events)
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";
import {syncAllFixtures} from "./syncFixtures";
import {updateLiveMatches, isWithinMatchHours} from "./syncLiveMatches";
import {sendEventNotifications} from "./sendNotifications";
import {autoFinalizeStaleMatches} from "./autoFinalizeMatches";
import {syncAllMatchStats, syncMatchStats, syncAllMatchStatsAndEvents} from "./syncMatchStats";
import {cleanupAllDuplicates, cleanupMatchDuplicates} from "./cleanupDuplicates";

// Initialize Firebase Admin
admin.initializeApp();

// Export standings update functions
export {updateAllStandings, updateStandingsManual} from "./updateStandings";

// Export banter notification function (triggers when user posts banter)
export {onBanterCreated} from "./onBanterCreated";

// Export game thread mention notification (triggers when user is @mentioned)
export {onGameThreadMessage} from "./onGameThreadMessage";

// Export moment comment mention notification (triggers when user is @mentioned in comment)
export {onMomentComment} from "./onMomentComment";

/**
 * Scheduled function: Sync all Premier League fixtures daily at 3 AM UTC
 * Cron: "0 3 * * *" = Every day at 3:00 AM
 */
export const syncAllFixturesScheduled = functions
  .runWith({
    timeoutSeconds: 540, // 9 minutes (max is 540 for scheduled functions)
    memory: "512MB",
  })
  .pubsub
  .schedule("0 3 * * *")
  .timeZone("UTC")
  .onRun(async (context) => {
    console.log("⏰ Scheduled fixture sync triggered");
    try {
      await syncAllFixtures();
      return null;
    } catch (error) {
      console.error("❌ Scheduled fixture sync failed:", error);
      throw error;
    }
  });

/**
 * Scheduled function: Update live matches every minute during match hours
 * Cron: "* 12-23,0 * * *" = Every minute from 12 PM UTC to 1 AM UTC
 * Covers 7:30 AM - 7:30 PM EST (with buffer)
 */
export const updateLiveMatchesScheduled = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .pubsub
  .schedule("* 12-23,0 * * *")
  .timeZone("UTC")
  .onRun(async (context) => {
    // Double-check we're in match hours (safety check)
    if (!isWithinMatchHours()) {
      console.log("⏰ Outside match hours, skipping...");
      return null;
    }
    
    try {
      await updateLiveMatches();
      return null;
    } catch (error) {
      console.error("❌ Scheduled live match update failed:", error);
      // Don't throw - we'll retry next minute
      return null;
    }
  });

/**
 * Scheduled function: Auto-finalize stale matches (safety net)
 * Cron: "0 *\/3 * * *" = Every 3 hours
 * Catches matches that started 5+ hours ago but are still marked as live
 * This is a backup in case live updates miss a match
 */
export const autoFinalizeStaleMatchesScheduled = functions
  .runWith({
    timeoutSeconds: 120,
    memory: "256MB",
  })
  .pubsub
  .schedule("0 */3 * * *")
  .timeZone("UTC")
  .onRun(async (context) => {
    console.log("⏰ Scheduled auto-finalize triggered");
    try {
      await autoFinalizeStaleMatches();
      return null;
    } catch (error) {
      console.error("❌ Scheduled auto-finalize failed:", error);
      return null;
    }
  });

/**
 * HTTP function: Manual fixture sync trigger
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/manualSyncFixtures
 */
export const manualSyncFixtures = functions
  .runWith({
    timeoutSeconds: 540,
    memory: "512MB",
  })
  .https
  .onRequest(async (req, res) => {
    console.log("🔧 Manual fixture sync triggered");
    
    try {
      await syncAllFixtures();
      res.status(200).json({
        success: true,
        message: "Fixture sync completed successfully",
        timestamp: Date.now(),
      });
    } catch (error) {
      console.error("❌ Manual fixture sync failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
        timestamp: Date.now(),
      });
    }
  });

/**
 * HTTP function: Manual live match update trigger
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/manualUpdateLive
 */
export const manualUpdateLive = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .https
  .onRequest(async (req, res) => {
    console.log("🔧 Manual live match update triggered (forced run)");
    
    try {
      // Force run even outside match hours (manual trigger should always run)
      await updateLiveMatches(true);
      res.status(200).json({
        success: true,
        message: "Live matches updated successfully",
        timestamp: Date.now(),
      });
    } catch (error) {
      console.error("❌ Manual live match update failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
        timestamp: Date.now(),
      });
    }
  });

/**
 * HTTP function: Get sync status
 * Usage: GET https://[region]-[project-id].cloudfunctions.net/getSyncStatus
 */
export const getSyncStatus = functions
  .https
  .onRequest(async (req, res) => {
    try {
      const db = admin.firestore();
      const metadataDoc = await db.collection("metadata").doc("syncStatus").get();
      
      if (!metadataDoc.exists) {
        res.status(200).json({
          success: true,
          data: null,
          message: "No sync has been performed yet",
        });
        return;
      }
      
      const data = metadataDoc.data();
      res.status(200).json({
        success: true,
        data: data,
      });
    } catch (error) {
      console.error("❌ Failed to get sync status:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: Create test match event for testing banter notifications
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/createTestEvent
 * Body: {
 *   "matchId": 123456,
 *   "eventType": "goal", // goal, card, substitution, var_, finalWhistle
 *   "teamId": 42,
 *   "teamName": "Arsenal",
 *   "player": "Bukayo Saka",
 *   "assist": "Martin Ødegaard",
 *   "minute": 45,
 *   "homeScore": 1,
 *   "awayScore": 0,
 *   "detail": "Normal Goal"
 * }
 */
export const createTestEvent = functions
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.set("Access-Control-Allow-Headers", "Content-Type");
    
    if (req.method === "OPTIONS") {
      res.status(204).send("");
      return;
    }
    
    if (req.method !== "POST") {
      res.status(405).json({error: "Method not allowed"});
      return;
    }
    
    try {
      const {
        matchId = 1234567,
        eventType = "goal",
        teamId = 42,
        teamName = "Arsenal",
        player = "Bukayo Saka",
        assist = "Martin Ødegaard",
        minute = 45,
        homeScore = 1,
        awayScore = 0,
        detail = "Normal Goal",
      } = req.body;
      
      // Create unique event ID
      const eventIndex = Math.floor(Math.random() * 1000);
      const eventId = `${matchId}_${eventType}_${minute}_${eventIndex}`;
      
      // Create event description
      let description = "";
      switch (eventType) {
      case "goal":
        description = assist ?
          `Goal by ${player}, Assisted by ${assist}` :
          `Goal by ${player}`;
        break;
      case "card":
        description = `${detail} for ${player}`;
        break;
      case "substitution":
        description = `${player} substituted`;
        break;
      case "var_":
        description = `VAR Decision: ${detail}`;
        break;
      case "finalWhistle":
        description = "Full Time";
        break;
      default:
        description = `Event: ${eventType}`;
      }
      
      // Create match event
      const matchEvent = {
        id: eventId,
        matchId: matchId,
        timestamp: admin.firestore.Timestamp.now(),
        minute: minute,
        eventType: eventType,
        description: description,
        teamId: teamId,
        teamName: teamName,
        player: player,
        assist: assist || null,
        homeScore: homeScore,
        awayScore: awayScore,
        detail: detail,
        banterCount: 0,
      };
      
      // Create test match (if it doesn't exist)
      const testMatch = {
        id: matchId,
        fixtureId: matchId,
        timestamp: Math.floor(Date.now() / 1000),
        date: new Date().toISOString(),
        status: "LIVE",
        statusLong: "In Play",
        elapsed: minute,
        homeTeamId: teamId === 42 ? 42 : 49,
        homeTeamName: teamId === 42 ? "Arsenal" : "Chelsea",
        homeTeamLogo: "https://media.api-sports.io/football/teams/42.png",
        awayTeamId: teamId === 42 ? 49 : 42,
        awayTeamName: teamId === 42 ? "Chelsea" : "Arsenal",
        awayTeamLogo: "https://media.api-sports.io/football/teams/49.png",
        homeGoals: homeScore,
        awayGoals: awayScore,
        leagueId: 39,
        leagueName: "Premier League",
        season: 2025,
      };
      
      // Save to Firestore
      const db = admin.firestore();
      
      // Save match (use set with merge to not overwrite if exists)
      await db.collection("matches").doc(`${matchId}`).set(testMatch, {merge: true});
      
      // Save event
      await db.collection("matchEvents").doc(eventId).set(matchEvent);
      
      console.log(`✅ Test match and event created: ${eventId}`);
      
      res.status(200).json({
        success: true,
        message: "Test match and event created successfully",
        match: testMatch,
        event: matchEvent,
      });
    } catch (error) {
      console.error("❌ Failed to create test event:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: Send test notification directly
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/sendTestNotification
 * Body: {
 *   "teamName": "Arsenal",     // Optional - defaults to Arsenal
 *   "awayTeam": "Chelsea",     // Optional - defaults to Ipswich Town
 *   "minute": 67,              // Optional - goal minute, defaults to 67
 *   "homeScore": 1,            // Optional - defaults to random
 *   "awayScore": 0,            // Optional - defaults to 0
 *   "useRealMatch": true       // Optional - try to find a real upcoming match for this team
 * }
 */
export const sendTestNotification = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.set("Access-Control-Allow-Headers", "Content-Type");
    
    if (req.method === "OPTIONS") {
      res.status(204).send("");
      return;
    }
    
    if (req.method !== "POST") {
      res.status(405).json({error: "Method not allowed"});
      return;
    }
    
    try {
      const {
        teamName = "Arsenal",
        awayTeam,
        minute = 67,
        homeScore,
        awayScore = 0,
        useRealMatch = false,
        bypassDedup = true,
        specifyMatchId,  // NEW: Directly specify a match ID
      } = req.body;
      
      const db = admin.firestore();
      let matchId: number;
      let homeTeam = teamName;
      let opponentTeam = awayTeam || "Ipswich Town";
      let homeTeamId = 42; // Default Arsenal ID
      let awayTeamId = 57; // Default Ipswich ID
      
      // NEW: If a specific match ID is provided, fetch that match
      if (specifyMatchId) {
        const matchDoc = await db.collection("matches").doc(`${specifyMatchId}`).get();
        if (matchDoc.exists) {
          const data = matchDoc.data()!;
          matchId = specifyMatchId;
          homeTeam = data.homeTeamName || teamName;
          opponentTeam = data.awayTeamName || awayTeam || "Unknown";
          homeTeamId = data.homeTeamId || 42;
          awayTeamId = data.awayTeamId || 57;
          console.log(`✅ Using specified match: ${homeTeam} vs ${opponentTeam} (ID: ${matchId})`);
        } else {
          console.log(`⚠️ Match ${specifyMatchId} not found, using test match`);
          matchId = specifyMatchId;
        }
      }
      // Try to find a real match for this team if requested
      else if (useRealMatch) {
        console.log(`🔍 Looking for real match involving ${teamName}...`);
        
        // Look for matches today or in the next 7 days
        const now = Date.now();
        const weekFromNow = now + (7 * 24 * 60 * 60 * 1000);
        const todayTimestamp = Math.floor(now / 1000);
        const weekTimestamp = Math.floor(weekFromNow / 1000);
        
        const matchesSnapshot = await db.collection("matches")
          .where("timestamp", ">=", todayTimestamp)
          .where("timestamp", "<=", weekTimestamp)
          .orderBy("timestamp")
          .limit(50)
          .get();
        
        // Find a match with the requested team
        const teamMatch = matchesSnapshot.docs.find((doc) => {
          const data = doc.data();
          return data.homeTeamName === teamName || data.awayTeamName === teamName;
        });
        
        if (teamMatch) {
          const data = teamMatch.data();
          matchId = data.id || parseInt(teamMatch.id, 10);
          homeTeam = data.homeTeamName;
          opponentTeam = data.awayTeamName;
          homeTeamId = data.homeTeamId || 42;
          awayTeamId = data.awayTeamId || 57;
          console.log(`✅ Found real match: ${homeTeam} vs ${opponentTeam} (ID: ${matchId})`);
        } else {
          console.log(`⚠️ No upcoming match found for ${teamName}, using test match`);
          matchId = Math.floor(Math.random() * 1000000) + 7000000;
        }
      } else {
        // Use random ID for test match (bypasses dedup)
        matchId = bypassDedup ? Math.floor(Math.random() * 1000000) + 7000000 : 9999999;
      }
      
      // Use provided score or random
      const finalHomeScore = homeScore !== undefined ? homeScore : Math.floor(Math.random() * 3) + 1;
      
      console.log(`🧪 Sending test notification for ${homeTeam} vs ${opponentTeam}`);
      console.log(`   Match ID: ${matchId}, Score: ${finalHomeScore}-${awayScore}, Minute: ${minute}`);
      
      // Create proper event ID (matching the parseEvents format for consistency)
      const minuteBucket = Math.floor(minute / 3) * 3;
      const scoreKey = `${finalHomeScore}-${awayScore}`;
      const eventId = `${matchId}_goal_${minuteBucket}_${homeTeamId}_${scoreKey}_0`;
      
      // Create test event
      const testEvent = {
        id: eventId,
        matchId: matchId,
        timestamp: admin.firestore.Timestamp.now(),
        minute: minute,
        eventType: "goal" as const,
        description: `Goal by Test Player (${homeTeam} ${finalHomeScore} - ${awayScore} ${opponentTeam})`,
        teamId: homeTeamId,
        teamName: homeTeam,
        player: "Test Player",
        assist: "Test Assist",
        homeScore: finalHomeScore,
        awayScore: awayScore,
        detail: "Normal Goal",
        banterCount: 0,
      };
      
      // Create/update test match in Firestore with complete data
      const testMatch = {
        id: matchId,
        fixtureId: matchId,
        timestamp: Math.floor(Date.now() / 1000),
        date: new Date().toISOString(),
        status: "LIVE",
        statusLong: "In Play",
        elapsed: minute,
        homeTeamId: homeTeamId,
        homeTeamName: homeTeam,
        homeTeamLogo: `https://media.api-sports.io/football/teams/${homeTeamId}.png`,
        awayTeamId: awayTeamId,
        awayTeamName: opponentTeam,
        awayTeamLogo: `https://media.api-sports.io/football/teams/${awayTeamId}.png`,
        homeGoals: finalHomeScore,
        awayGoals: awayScore,
        leagueId: 39,
        leagueName: "Premier League",
        season: 2025,
        lastUpdated: Date.now(),
      };
      
      // Save match to Firestore
      await db.collection("matches").doc(`${matchId}`).set(testMatch, {merge: true});
      console.log(`✅ Match saved to Firestore`);
      
      // IMPORTANT: Save event to matchEvents collection so notification handler can find it!
      await db.collection("matchEvents").doc(eventId).set(testEvent);
      console.log(`✅ Event saved to matchEvents: ${eventId}`);
      
      // Call sendEventNotifications directly
      await sendEventNotifications(testEvent);
      
      res.status(200).json({
        success: true,
        message: "Test notification sent successfully",
        matchId: matchId,
        eventId: eventId,
        match: `${homeTeam} ${finalHomeScore} - ${awayScore} ${opponentTeam}`,
        minute: minute,
        note: "Check your device for the notification. Tap it to open camera for posting banter!",
      });
    } catch (error) {
      console.error("❌ Failed to send test notification:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: List today's matches and their events
 * Usage: GET https://[region]-[project-id].cloudfunctions.net/listTodaysMatches
 */
export const listTodaysMatches = functions
  .https
  .onRequest(async (req, res) => {
    res.set("Access-Control-Allow-Origin", "*");
    
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Methods", "GET, POST");
      res.set("Access-Control-Allow-Headers", "Content-Type");
      res.status(204).send("");
      return;
    }
    
    try {
      const db = admin.firestore();
      
      // Get today's date range (UTC)
      const now = new Date();
      const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate());
      const todayEnd = new Date(todayStart.getTime() + 24 * 60 * 60 * 1000);
      
      const startTimestamp = Math.floor(todayStart.getTime() / 1000);
      const endTimestamp = Math.floor(todayEnd.getTime() / 1000);
      
      console.log(`📅 Looking for matches between ${todayStart.toISOString()} and ${todayEnd.toISOString()}`);
      
      // Query matches for today
      const matchesSnapshot = await db.collection("matches")
        .where("timestamp", ">=", startTimestamp)
        .where("timestamp", "<=", endTimestamp)
        .orderBy("timestamp")
        .limit(20)
        .get();
      
      const matches: any[] = [];
      
      for (const doc of matchesSnapshot.docs) {
        const data = doc.data();
        
        // Fetch events for this match
        const eventsSnapshot = await db.collection("matchEvents")
          .where("matchId", "==", data.id || parseInt(doc.id, 10))
          .get();
        
        const events = eventsSnapshot.docs.map((eventDoc) => {
          const eventData = eventDoc.data();
          return {
            id: eventDoc.id,
            minute: eventData.minute,
            type: eventData.eventType,
            description: eventData.description,
            score: `${eventData.homeScore}-${eventData.awayScore}`,
          };
        }).sort((a, b) => a.minute - b.minute);
        
        matches.push({
          matchId: data.id || parseInt(doc.id, 10),
          homeTeam: data.homeTeamName,
          awayTeam: data.awayTeamName,
          score: `${data.homeGoals ?? 0}-${data.awayGoals ?? 0}`,
          status: data.status,
          events: events,
        });
      }
      
      res.status(200).json({
        success: true,
        date: todayStart.toISOString().split("T")[0],
        matchCount: matches.length,
        matches: matches,
      });
    } catch (error) {
      console.error("❌ Failed to list matches:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: Sync statistics AND events for all finished matches this season
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/syncAllStatsAndEventsManual
 * WARNING: This will use many API calls (2 per match - one for stats, one for fixture)
 */
export const syncAllStatsAndEventsManual = functions
  .runWith({
    timeoutSeconds: 540, // 9 minutes
    memory: "512MB",
  })
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Methods", "POST");
      res.set("Access-Control-Allow-Headers", "Content-Type");
      res.status(204).send("");
      return;
    }
    
    try {
      console.log("🔧 Manual bulk statistics AND events sync triggered");
      await syncAllMatchStatsAndEvents();
      res.status(200).json({
        success: true,
        message: "Bulk statistics and events sync completed successfully",
      });
    } catch (error) {
      console.error("❌ Bulk sync failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: Sync statistics for all finished matches this season (legacy)
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/syncAllStatsManual
 * WARNING: This will use many API calls (one per match)
 */
export const syncAllStatsManual = functions
  .runWith({
    timeoutSeconds: 540, // 9 minutes
    memory: "512MB",
  })
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Methods", "POST");
      res.set("Access-Control-Allow-Headers", "Content-Type");
      res.status(204).send("");
      return;
    }
    
    try {
      console.log("🔧 Manual bulk statistics sync triggered");
      await syncAllMatchStats();
      res.status(200).json({
        success: true,
        message: "Bulk statistics sync completed successfully",
      });
    } catch (error) {
      console.error("❌ Bulk statistics sync failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP function: Sync statistics for a specific match
 * Usage: POST https://[region]-[project-id].cloudfunctions.net/syncMatchStatsManual
 * Body: { "matchId": 12345 }
 */
export const syncMatchStatsManual = functions
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Methods", "POST");
      res.set("Access-Control-Allow-Headers", "Content-Type");
      res.status(204).send("");
      return;
    }
    
    try {
      const matchId = req.body?.matchId;
      
      if (!matchId) {
        res.status(400).json({
          success: false,
          error: "Missing matchId in request body",
        });
        return;
      }
      
      console.log(`🔧 Manual statistics sync triggered for match ${matchId}`);
      await syncMatchStats(matchId);
      
      res.status(200).json({
        success: true,
        message: `Statistics synced successfully for match ${matchId}`,
      });
    } catch (error) {
      console.error("❌ Statistics sync failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * Manual endpoint: Cleanup duplicate match events
 * This removes duplicate events caused by API sending same event twice
 * 
 * POST /cleanupDuplicates
 * Body: { "daysBack": 7 } (optional, defaults to 7)
 * OR: { "matchId": 12345 } (to clean a specific match)
 */
export const cleanupDuplicatesManual = functions
  .runWith({
    timeoutSeconds: 540, // 9 minutes
    memory: "512MB",
  })
  .https
  .onRequest(async (req, res) => {
    // Enable CORS
    res.set("Access-Control-Allow-Origin", "*");
    
    if (req.method === "OPTIONS") {
      res.set("Access-Control-Allow-Methods", "POST");
      res.set("Access-Control-Allow-Headers", "Content-Type");
      res.status(204).send("");
      return;
    }
    
    try {
      const matchId = req.body?.matchId;
      const daysBack = req.body?.daysBack || 7;
      
      if (matchId) {
        // Clean specific match
        console.log(`🧹 Cleaning duplicates for match ${matchId}...`);
        const result = await cleanupMatchDuplicates(matchId);
        
        res.status(200).json({
          success: true,
          message: `Cleaned match ${matchId}`,
          deleted: result.deleted,
          kept: result.kept,
        });
      } else {
        // Clean all recent matches
        console.log(`🧹 Cleaning duplicates for last ${daysBack} days...`);
        await cleanupAllDuplicates(daysBack);
        
        res.status(200).json({
          success: true,
          message: `Cleaned duplicates for last ${daysBack} days`,
        });
      }
    } catch (error) {
      console.error("❌ Cleanup failed:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

/**
 * HTTP endpoint to delete test matches
 * Removes matches with status "LIVE" that have matchIds > 7000000 (test matches)
 * 
 * Usage:
 * curl -X POST https://us-central1-banter-playful-project.cloudfunctions.net/deleteTestMatches
 */
export const deleteTestMatches = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .https
  .onRequest(async (req, res) => {
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    res.set("Access-Control-Allow-Headers", "Content-Type");
    
    if (req.method === "OPTIONS") {
      res.status(204).send("");
      return;
    }
    
    try {
      const db = admin.firestore();
      
      // Find all "LIVE" matches
      const liveSnapshot = await db.collection("matches")
        .where("status", "in", ["LIVE", "1H", "2H", "HT", "ET", "P"])
        .get();
      
      console.log(`🔍 Found ${liveSnapshot.docs.length} live matches`);
      
      const testMatches: Array<{id: string; homeTeam: string; awayTeam: string; status: string}> = [];
      const batch = db.batch();
      let deleteCount = 0;
      
      for (const doc of liveSnapshot.docs) {
        const data = doc.data();
        const matchId = parseInt(doc.id);
        
        // Test matches have IDs > 7000000 or == 9999999
        if (matchId > 7000000 || matchId === 9999999) {
          testMatches.push({
            id: doc.id,
            homeTeam: data.homeTeamName || "Unknown",
            awayTeam: data.awayTeamName || "Unknown",
            status: data.status || "Unknown",
          });
          batch.delete(doc.ref);
          deleteCount++;
          
          // Also delete any associated matchEvents
          const eventsSnapshot = await db.collection("matchEvents")
            .where("matchId", "==", matchId)
            .get();
          
          for (const eventDoc of eventsSnapshot.docs) {
            batch.delete(eventDoc.ref);
          }
          
          console.log(`🗑️ Marked for deletion: ${doc.id} (${data.homeTeamName} vs ${data.awayTeamName})`);
        }
      }
      
      if (deleteCount > 0) {
        await batch.commit();
        console.log(`✅ Deleted ${deleteCount} test matches`);
      }
      
      res.status(200).json({
        success: true,
        message: `Deleted ${deleteCount} test matches`,
        deletedMatches: testMatches,
      });
    } catch (error) {
      console.error("❌ Failed to delete test matches:", error);
      res.status(500).json({
        success: false,
        error: error instanceof Error ? error.message : "Unknown error",
      });
    }
  });

