/**
 * Banter Notification System v2
 * 
 * Smart notifications with combined score + banter prompts
 * 
 * Level 1 (Essential):
 * - Your team: score updates + banter prompt when YOU score
 * - Friends' teams: banter prompt when friend's team concedes
 * - @mentions
 * - Match start/end for your team
 * 
 * Level 2 (More):
 * - Everything in Level 1
 * - Hated teams: score updates + banter prompt when they concede
 * - Liked teams: score updates only (no banter prompts)
 * - Match start/end for hated/liked teams
 */

import * as admin from "firebase-admin";
import { MatchEvent } from "./parseEvents";

const DEFAULT_NOTIFICATION_LEVEL = 1;

interface UserData {
  fcmToken?: string;
  username?: string;
  notificationLevel?: number;
  mainTeam?: { id: number; name: string };
  likedTeams?: Array<{ id: number; name: string }>;
  hatedTeams?: Array<{ id: number; name: string }>;
}

interface FriendWithTeam {
  odId: string;
  username: string;
  teamName: string;
}

/**
 * Get all friends and their main teams for a user
 */
async function getFriendsWithTeams(userId: string): Promise<FriendWithTeam[]> {
  const db = admin.firestore();
  const friends: FriendWithTeam[] = [];

  // Query friendships where user is userId1 or userId2
  const [asUser1, asUser2] = await Promise.all([
    db.collection("friendships")
      .where("userId1", "==", userId)
      .where("status", "==", "accepted")
      .get(),
    db.collection("friendships")
      .where("userId2", "==", userId)
      .where("status", "==", "accepted")
      .get(),
  ]);

  const friendIds: string[] = [];
  asUser1.docs.forEach((doc) => friendIds.push(doc.data().userId2));
  asUser2.docs.forEach((doc) => friendIds.push(doc.data().userId1));

  // Get friend profiles
  for (const odId of friendIds) {
    const userDoc = await db.collection("users").doc(odId).get();
    if (userDoc.exists) {
      const data = userDoc.data();
      if (data?.mainTeam?.name) {
        friends.push({
          odId,
          username: data.username || "friend",
          teamName: data.mainTeam.name,
        });
      }
    }
  }

  return friends;
}

/**
 * Check dedup for score state
 */
async function shouldSendForScore(
  userId: string,
  matchId: number,
  homeScore: number,
  awayScore: number,
  notificationType: string
): Promise<boolean> {
  const db = admin.firestore();
  const scoreKey = `${matchId}_${notificationType}_${homeScore}-${awayScore}`;

  const dedupRef = db
    .collection("userNotifications")
    .doc(userId)
    .collection("scores")
    .doc(scoreKey);

  const dedupDoc = await dedupRef.get();

  if (dedupDoc.exists) {
    return false;
  }

  await dedupRef.set({
    matchId,
    score: `${homeScore}-${awayScore}`,
    notificationType,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
  });

  return true;
}

/**
 * Check daily notification cap
 */
async function isUnderDailyCap(userId: string, cap: number = 30): Promise<boolean> {
  const db = admin.firestore();
  const today = new Date().toISOString().split("T")[0];

  const countRef = db
    .collection("userNotifications")
    .doc(userId)
    .collection("dailyCounts")
    .doc(today);

  const countDoc = await countRef.get();
  const currentCount = countDoc.data()?.count || 0;

  if (currentCount >= cap) {
    return false;
  }

  await countRef.set(
    { count: admin.firestore.FieldValue.increment(1) },
    { merge: true }
  );

  return true;
}

/**
 * Determine which team scored based on score change
 */
function getScoringTeam(
  event: MatchEvent,
  homeTeam: string,
  awayTeam: string
): { scoringTeam: string; concedingTeam: string; isHomeGoal: boolean } {
  // The event.teamName tells us who scored
  const scoringTeam = event.teamName || homeTeam; // Default to home if missing
  const isHomeGoal = scoringTeam === homeTeam;
  return {
    scoringTeam,
    concedingTeam: isHomeGoal ? awayTeam : homeTeam,
    isHomeGoal,
  };
}

/**
 * Determine the score status for a team (winning, losing, drawing)
 */
function getTeamScoreStatus(
  teamName: string,
  homeTeam: string,
  homeScore: number,
  awayScore: number
): "winning" | "losing" | "drawing" {
  const isHomeTeam = teamName === homeTeam;
  
  if (homeScore === awayScore) {
    return "drawing";
  }
  
  if (isHomeTeam) {
    return homeScore > awayScore ? "winning" : "losing";
  } else {
    return awayScore > homeScore ? "winning" : "losing";
  }
}

/**
 * Build notification message based on context
 * Now accurately reflects score status (losing/drawing/winning)
 */
function buildNotification(
  homeTeam: string,
  awayTeam: string,
  homeScore: number,
  awayScore: number,
  context: {
    type: "own_team_scores" | "own_team_concedes" | "friend_team_concedes" | "hated_team_concedes" | "hated_team_scores" | "liked_team_update";
    friendUsername?: string;
    teamName?: string;
  }
): { title: string; body: string; includeBanterPrompt: boolean } {
  const scoreString = `${homeTeam} ${homeScore} - ${awayScore} ${awayTeam}`;
  
  // Get accurate score status for the team being mentioned
  const teamStatus = context.teamName 
    ? getTeamScoreStatus(context.teamName, homeTeam, homeScore, awayScore)
    : "drawing";

  switch (context.type) {
    case "own_team_scores":
      return {
        title: "🔥 Post your banter!",
        body: `${context.teamName} just scored! ${scoreString}`,
        includeBanterPrompt: true,
      };

    case "own_team_concedes":
      return {
        title: scoreString,
        body: `${context.teamName} conceded`,
        includeBanterPrompt: false,
      };

    case "friend_team_concedes": {
      // Use accurate status - "conceded" doesn't mean "losing"!
      let statusText: string;
      if (teamStatus === "losing") {
        statusText = "is losing";
      } else if (teamStatus === "drawing") {
        statusText = "just conceded the equalizer";
      } else {
        statusText = "conceded"; // Still winning but conceded
      }
      
      return {
        title: "🔥 Post your banter!",
        body: `@${context.friendUsername}'s ${context.teamName} ${statusText}! ${scoreString}`,
        includeBanterPrompt: true,
      };
    }

    case "hated_team_concedes": {
      // Use accurate status
      let statusText: string;
      if (teamStatus === "losing") {
        statusText = "is losing";
      } else if (teamStatus === "drawing") {
        statusText = "just conceded the equalizer";
      } else {
        statusText = "conceded"; // Still winning
      }
      
      return {
        title: "🔥 Post your banter!",
        body: `${context.teamName} ${statusText}! ${scoreString}`,
        includeBanterPrompt: true,
      };
    }

    case "hated_team_scores":
      return {
        title: scoreString,
        body: `${context.teamName} scored`,
        includeBanterPrompt: false,
      };

    case "liked_team_update":
      return {
        title: scoreString,
        body: "Tap for details",
        includeBanterPrompt: false,
      };

    default:
      return {
        title: scoreString,
        body: "Tap for details",
        includeBanterPrompt: false,
      };
  }
}

/**
 * Main notification function - v2 with smart combined notifications
 */
export async function sendEventNotifications(event: MatchEvent): Promise<void> {
  const db = admin.firestore();

  console.log(`📲 Processing event: ${event.eventType} for match ${event.matchId}`);

  // Only process goals for now (can add red cards later)
  const isGoal = event.eventType === "goal";

  if (!isGoal) {
    console.log("⏭️ Not a goal, skipping");
    return;
  }

  // Get match details
  const matchDoc = await db.collection("matches").doc(event.matchId.toString()).get();
  if (!matchDoc.exists) {
    console.log("⚠️ Match not found");
    return;
  }

  const matchData = matchDoc.data();
  const homeTeam = matchData?.homeTeamName || "Home";
  const awayTeam = matchData?.awayTeamName || "Away";
  const homeTeamId = matchData?.homeTeamId;
  const awayTeamId = matchData?.awayTeamId;

  console.log(`🏟️ ${homeTeam} vs ${awayTeam}`);
  console.log(`📊 Score: ${event.homeScore}-${event.awayScore}`);

  const { scoringTeam, concedingTeam } = getScoringTeam(event, homeTeam, awayTeam);
  console.log(`⚽ ${scoringTeam} scored, ${concedingTeam} conceded`);

  // Get all users with FCM tokens
  const usersSnapshot = await db.collection("users")
    .where("fcmToken", "!=", null)
    .get();

  console.log(`👥 ${usersSnapshot.size} users with tokens`);

  const messagesToSend: admin.messaging.Message[] = [];
  const userIds: string[] = [];

  for (const userDoc of usersSnapshot.docs) {
    const odId = userDoc.id;
    const userData = userDoc.data() as UserData;

    if (!userData.fcmToken) continue;

    const userTeam = userData.mainTeam?.name || "";
    const likedTeams = userData.likedTeams?.map((t) => t.name) || [];
    const hatedTeams = userData.hatedTeams?.map((t) => t.name) || [];
    const notificationLevel = userData.notificationLevel || DEFAULT_NOTIFICATION_LEVEL;

    // Determine user's relationship to this match
    const supportsHome = userTeam === homeTeam;
    const supportsAway = userTeam === awayTeam;
    const userTeamScored = (supportsHome && scoringTeam === homeTeam) || (supportsAway && scoringTeam === awayTeam);
    const userTeamConceded = (supportsHome && concedingTeam === homeTeam) || (supportsAway && concedingTeam === awayTeam);

    const hatesHome = hatedTeams.includes(homeTeam);
    const hatesAway = hatedTeams.includes(awayTeam);
    const hatedTeamConceded = (hatesHome && concedingTeam === homeTeam) || (hatesAway && concedingTeam === awayTeam);
    const hatedTeamScored = (hatesHome && scoringTeam === homeTeam) || (hatesAway && scoringTeam === awayTeam);

    const likesHome = likedTeams.includes(homeTeam);
    const likesAway = likedTeams.includes(awayTeam);
    const likesTeamInMatch = likesHome || likesAway;

    // Check friend relationships for this match
    const friends = await getFriendsWithTeams(odId);
    const friendsWithConcedingTeam = friends.filter((f) => f.teamName === concedingTeam);

    let notification: { title: string; body: string; includeBanterPrompt: boolean } | null = null;
    let notificationType = "";

    // Level 1: Essential
    if (notificationLevel >= 1) {
      // Your team scored - banter prompt!
      if (userTeamScored) {
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "own_team_scores",
          teamName: userTeam,
        });
        notificationType = "own_team_scores";
      }
      // Your team conceded - score update only
      else if (userTeamConceded) {
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "own_team_concedes",
          teamName: userTeam,
        });
        notificationType = "own_team_concedes";
      }
      // Friend's team conceded - banter prompt!
      else if (friendsWithConcedingTeam.length > 0) {
        const friend = friendsWithConcedingTeam[0]; // Pick first friend
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "friend_team_concedes",
          friendUsername: friend.username,
          teamName: concedingTeam,
        });
        notificationType = "friend_team_concedes";
      }
    }

    // Level 2: More (hated teams + liked teams)
    if (notificationLevel >= 2 && !notification) {
      // Hated team conceded - banter prompt!
      if (hatedTeamConceded) {
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "hated_team_concedes",
          teamName: concedingTeam,
        });
        notificationType = "hated_team_concedes";
      }
      // Hated team scored - score update only
      else if (hatedTeamScored) {
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "hated_team_scores",
          teamName: scoringTeam,
        });
        notificationType = "hated_team_scores";
      }
      // Liked team update - score only
      else if (likesTeamInMatch) {
        notification = buildNotification(homeTeam, awayTeam, event.homeScore, event.awayScore, {
          type: "liked_team_update",
        });
        notificationType = "liked_team_update";
      }
    }

    // No notification for this user
    if (!notification) {
      continue;
    }

    // Check dedup
    const shouldSend = await shouldSendForScore(
      odId,
      event.matchId,
      event.homeScore,
      event.awayScore,
      notificationType
    );

    if (!shouldSend) {
      console.log(`⏭️ ${odId} already notified for this score`);
      continue;
    }

    // Check daily cap
    const underCap = await isUnderDailyCap(odId);
    if (!underCap) {
      console.log(`⏭️ ${odId} over daily notification cap`);
      continue;
    }

    // Build FCM message with deep link data
    // Include eventId and minute so app can fetch the correct event
    messagesToSend.push({
      token: userData.fcmToken,
      notification: {
        title: notification.title,
        body: notification.body,
      },
      data: {
        type: notification.includeBanterPrompt ? "banter_prompt" : "score_update",
        matchId: event.matchId.toString(),
        eventId: event.id,  // Event ID for fetching from Firestore
        minute: event.minute.toString(),  // Event minute for proper moment grouping
        homeTeam,
        awayTeam,
        homeTeamId: homeTeamId?.toString() || "",
        awayTeamId: awayTeamId?.toString() || "",
        score: `${event.homeScore}-${event.awayScore}`,
        openCamera: notification.includeBanterPrompt ? "true" : "false",
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
            badge: 1,
          },
        },
      },
    });

    userIds.push(odId);
    console.log(`✅ Queued ${notificationType} for ${userData.username || odId}`);
  }

  console.log(`📤 Sending ${messagesToSend.length} notifications`);

  if (messagesToSend.length === 0) {
    return;
  }

  // Send in batches
  const batchSize = 500;
  let successCount = 0;
  let failureCount = 0;

  for (let i = 0; i < messagesToSend.length; i += batchSize) {
    const batch = messagesToSend.slice(i, i + batchSize);
    const batchUserIds = userIds.slice(i, i + batchSize);

    try {
      const response = await admin.messaging().sendEach(batch);
      successCount += response.successCount;
      failureCount += response.failureCount;

      // Handle invalid tokens
      response.responses.forEach((resp, idx) => {
        if (!resp.success) {
          const errorCode = resp.error?.code;
          if (
            errorCode === "messaging/invalid-registration-token" ||
            errorCode === "messaging/registration-token-not-registered"
          ) {
            db.collection("users")
              .doc(batchUserIds[idx])
              .update({ fcmToken: admin.firestore.FieldValue.delete() })
              .catch(() => {});
          }
        }
      });
    } catch (error) {
      console.error(`❌ Batch error: ${error}`);
      failureCount += batch.length;
    }
  }

  console.log(`✅ Sent: ${successCount} success, ${failureCount} failed`);
}

/**
 * Send match start notification
 */
export async function sendMatchStartNotification(
  matchId: number,
  homeTeam: string,
  awayTeam: string,
  homeTeamId: number,
  awayTeamId: number
): Promise<void> {
  const db = admin.firestore();

  console.log(`🏟️ Sending match start notifications for ${homeTeam} vs ${awayTeam}`);

  const usersSnapshot = await db.collection("users")
    .where("fcmToken", "!=", null)
    .get();

  const messagesToSend: admin.messaging.Message[] = [];

  for (const userDoc of usersSnapshot.docs) {
    const userData = userDoc.data() as UserData;
    if (!userData.fcmToken) continue;

    const userTeam = userData.mainTeam?.name || "";
    const likedTeams = userData.likedTeams?.map((t) => t.name) || [];
    const hatedTeams = userData.hatedTeams?.map((t) => t.name) || [];
    const notificationLevel = userData.notificationLevel || DEFAULT_NOTIFICATION_LEVEL;

    const supportsTeamInMatch = userTeam === homeTeam || userTeam === awayTeam;
    const hatesTeamInMatch = hatedTeams.includes(homeTeam) || hatedTeams.includes(awayTeam);
    const likesTeamInMatch = likedTeams.includes(homeTeam) || likedTeams.includes(awayTeam);

    let shouldNotify = false;

    // Level 1: Only your team
    if (notificationLevel >= 1 && supportsTeamInMatch) {
      shouldNotify = true;
    }

    // Level 2: Also hated and liked teams
    if (notificationLevel >= 2 && (hatesTeamInMatch || likesTeamInMatch)) {
      shouldNotify = true;
    }

    if (!shouldNotify) continue;

    messagesToSend.push({
      token: userData.fcmToken,
      notification: {
        title: "⚽ Match Starting!",
        body: `${homeTeam} vs ${awayTeam} is about to kick off`,
      },
      data: {
        type: "match_start",
        matchId: matchId.toString(),
        homeTeam,
        awayTeam,
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });
  }

  if (messagesToSend.length > 0) {
    const response = await admin.messaging().sendEach(messagesToSend);
    console.log(`✅ Match start notifications: ${response.successCount} sent`);
  }
}

/**
 * Send match end (FT) notification
 */
export async function sendMatchEndNotification(
  matchId: number,
  homeTeam: string,
  awayTeam: string,
  homeScore: number,
  awayScore: number
): Promise<void> {
  const db = admin.firestore();

  console.log(`🏁 Sending FT notifications for ${homeTeam} ${homeScore}-${awayScore} ${awayTeam}`);

  const usersSnapshot = await db.collection("users")
    .where("fcmToken", "!=", null)
    .get();

  const messagesToSend: admin.messaging.Message[] = [];

  for (const userDoc of usersSnapshot.docs) {
    const userData = userDoc.data() as UserData;
    if (!userData.fcmToken) continue;

    const userTeam = userData.mainTeam?.name || "";
    const likedTeams = userData.likedTeams?.map((t) => t.name) || [];
    const hatedTeams = userData.hatedTeams?.map((t) => t.name) || [];
    const notificationLevel = userData.notificationLevel || DEFAULT_NOTIFICATION_LEVEL;

    const supportsTeamInMatch = userTeam === homeTeam || userTeam === awayTeam;
    const hatesTeamInMatch = hatedTeams.includes(homeTeam) || hatedTeams.includes(awayTeam);
    const likesTeamInMatch = likedTeams.includes(homeTeam) || likedTeams.includes(awayTeam);

    let shouldNotify = false;

    if (notificationLevel >= 1 && supportsTeamInMatch) {
      shouldNotify = true;
    }

    if (notificationLevel >= 2 && (hatesTeamInMatch || likesTeamInMatch)) {
      shouldNotify = true;
    }

    if (!shouldNotify) continue;

    messagesToSend.push({
      token: userData.fcmToken,
      notification: {
        title: `FT: ${homeTeam} ${homeScore} - ${awayScore} ${awayTeam}`,
        body: "Match has ended",
      },
      data: {
        type: "match_end",
        matchId: matchId.toString(),
        homeTeam,
        awayTeam,
        score: `${homeScore}-${awayScore}`,
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });
  }

  if (messagesToSend.length > 0) {
    const response = await admin.messaging().sendEach(messagesToSend);
    console.log(`✅ FT notifications: ${response.successCount} sent`);
  }
}

/**
 * Send notification when friend posts first prematch banter for a game
 */
export async function sendFriendPostedBanterNotification(
  odId: string,
  odUsername: string,
  matchId: number,
  homeTeam: string,
  awayTeam: string
): Promise<void> {
  const db = admin.firestore();

  console.log(`📸 @${odUsername} posted prematch banter for ${homeTeam} vs ${awayTeam}`);

  // Check if we already sent this notification for this match
  const dedupRef = db.collection("prematchBanterNotifications").doc(`${matchId}`);
  const dedupDoc = await dedupRef.get();

  if (dedupDoc.exists) {
    console.log("⏭️ Already sent prematch banter notification for this match");
    return;
  }

  // Mark as sent
  await dedupRef.set({
    firstPosterId: odId,
    firstPosterUsername: odUsername,
    matchId,
    timestamp: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Get poster's friends
  const friends = await getFriendsWithTeams(odId);
  const friendIds = friends.map((f) => f.odId);

  if (friendIds.length === 0) {
    console.log("⏭️ No friends to notify");
    return;
  }

  // Get friend user documents
  const messagesToSend: admin.messaging.Message[] = [];

  for (const odId of friendIds) {
    const userDoc = await db.collection("users").doc(odId).get();
    if (!userDoc.exists) continue;

    const userData = userDoc.data() as UserData;
    if (!userData.fcmToken) continue;

    // Check if this game is on their banter tab (their team, hated team, or friend's team)
    const userTeam = userData.mainTeam?.name || "";
    const hatedTeams = userData.hatedTeams?.map((t) => t.name) || [];
    const userFriends = await getFriendsWithTeams(odId);
    const friendTeams = userFriends.map((f) => f.teamName);

    const gameOnTheirTab =
      userTeam === homeTeam ||
      userTeam === awayTeam ||
      hatedTeams.includes(homeTeam) ||
      hatedTeams.includes(awayTeam) ||
      friendTeams.includes(homeTeam) ||
      friendTeams.includes(awayTeam);

    if (!gameOnTheirTab) {
      continue;
    }

    messagesToSend.push({
      token: userData.fcmToken,
      notification: {
        title: `📸 @${odUsername} posted a prematch banter`,
        body: `${homeTeam} vs ${awayTeam} - Post yours!`,
      },
      data: {
        type: "friend_prematch_banter",
        matchId: matchId.toString(),
        homeTeam,
        awayTeam,
        openCamera: "true",
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });
  }

  if (messagesToSend.length > 0) {
    const response = await admin.messaging().sendEach(messagesToSend);
    console.log(`✅ Friend banter notifications: ${response.successCount} sent`);
  }
}
