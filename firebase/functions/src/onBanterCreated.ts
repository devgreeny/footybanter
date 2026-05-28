/**
 * Cloud Function: onBanterCreated
 * Triggers when a user posts banter and notifies relevant friends
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";

interface BanterDocument {
  id: string;
  userId: string;
  username?: string;
  matchId: number;
  matchEventId?: string;  // Links to specific match event for moment grouping
  minute: number;
  score: string;
  rivalTeam: string;
  targetFriendNames?: string[];
  timestamp: admin.firestore.Timestamp;
  visibility?: string;
}

interface UserProfile {
  fcmToken?: string;
  username: string;
  notificationLevel?: number; // 1=Essential, 2=Friends&Team, 3=All
  mainTeam?: {
    id: number;
    name: string;
  };
  likedTeams?: Array<{
    id: number;
    name: string;
  }>;
  hatedTeams?: Array<{
    id: number;
    name: string;
  }>;
  // Legacy fields
  selectedTeamId?: number;
  selectedTeamName?: string;
}

interface MatchData {
  homeTeamId: number;
  homeTeamName: string;
  awayTeamId: number;
  awayTeamName: string;
  homeGoals: number | null;
  awayGoals: number | null;
  status: string;
}

interface NotificationRecord {
  lastNotifiedAt: admin.firestore.Timestamp;
  notificationCount: number;
  posterIds: string[];
}

// Constants
const GROUPING_WINDOW_MS = 5 * 60 * 1000; // 5 minutes
const MAX_NOTIFICATIONS_PER_MATCH = 3;

/**
 * Get all friend user IDs for a given user
 */
async function getFriendIds(
  db: admin.firestore.Firestore,
  userId: string
): Promise<string[]> {
  const friendIds: string[] = [];

  // Query friendships where user is userId1
  const friendships1 = await db.collection("friendships")
    .where("userId1", "==", userId)
    .where("status", "==", "accepted")
    .get();

  friendships1.docs.forEach((doc) => {
    const data = doc.data();
    if (data.userId2) {
      friendIds.push(data.userId2);
    }
  });

  // Query friendships where user is userId2
  const friendships2 = await db.collection("friendships")
    .where("userId2", "==", userId)
    .where("status", "==", "accepted")
    .get();

  friendships2.docs.forEach((doc) => {
    const data = doc.data();
    if (data.userId1) {
      friendIds.push(data.userId1);
    }
  });

  return [...new Set(friendIds)]; // Remove duplicates
}

/**
 * Check if a friend has a connection to the match
 * (their main/liked team is playing, or their hated team is playing)
 */
function hasMatchConnection(
  profile: UserProfile,
  homeTeamName: string,
  awayTeamName: string
): boolean {
  // Check main team
  const mainTeamName = profile.mainTeam?.name || profile.selectedTeamName;
  if (mainTeamName === homeTeamName || mainTeamName === awayTeamName) {
    return true;
  }

  // Check liked teams
  if (profile.likedTeams) {
    for (const team of profile.likedTeams) {
      if (team.name === homeTeamName || team.name === awayTeamName) {
        return true;
      }
    }
  }

  // Check hated teams
  if (profile.hatedTeams) {
    for (const team of profile.hatedTeams) {
      if (team.name === homeTeamName || team.name === awayTeamName) {
        return true;
      }
    }
  }

  return false;
}

/**
 * Check deduplication rules and return whether we should send notification
 */
async function shouldSendNotification(
  db: admin.firestore.Firestore,
  recipientId: string,
  matchId: number,
  posterId: string
): Promise<{shouldSend: boolean; isGrouped: boolean; existingCount: number}> {
  const dedupRef = db.collection("banterNotifications")
    .doc(recipientId)
    .collection("matches")
    .doc(matchId.toString());

  const dedupDoc = await dedupRef.get();

  if (!dedupDoc.exists) {
    // First notification for this match - always send
    return {shouldSend: true, isGrouped: false, existingCount: 0};
  }

  const data = dedupDoc.data() as NotificationRecord;

  // Check if we've hit the per-match limit
  if (data.notificationCount >= MAX_NOTIFICATIONS_PER_MATCH) {
    console.log(`   ⏭️ Max notifications reached for match ${matchId}`);
    return {shouldSend: false, isGrouped: false, existingCount: data.notificationCount};
  }

  // Check if same poster already triggered a notification
  if (data.posterIds && data.posterIds.includes(posterId)) {
    console.log(`   ⏭️ Same poster ${posterId} already notified`);
    return {shouldSend: false, isGrouped: false, existingCount: data.notificationCount};
  }

  // Check if within grouping window (5 minutes)
  const lastNotified = data.lastNotifiedAt?.toMillis() || 0;
  const now = Date.now();
  const isWithinWindow = (now - lastNotified) < GROUPING_WINDOW_MS;

  if (isWithinWindow) {
    // Within grouping window - this will be grouped
    return {shouldSend: true, isGrouped: true, existingCount: data.notificationCount};
  }

  // Outside window - send new notification
  return {shouldSend: true, isGrouped: false, existingCount: data.notificationCount};
}

/**
 * Record that a notification was sent
 */
async function recordNotification(
  db: admin.firestore.Firestore,
  recipientId: string,
  matchId: number,
  posterId: string
): Promise<void> {
  const dedupRef = db.collection("banterNotifications")
    .doc(recipientId)
    .collection("matches")
    .doc(matchId.toString());

  await dedupRef.set({
    lastNotifiedAt: admin.firestore.FieldValue.serverTimestamp(),
    notificationCount: admin.firestore.FieldValue.increment(1),
    posterIds: admin.firestore.FieldValue.arrayUnion(posterId),
  }, {merge: true});
}

/**
 * Build notification content based on context
 */
function buildNotificationContent(
  posterUsername: string,
  homeTeamName: string,
  awayTeamName: string,
  score: string,
  minute: number,
  isTargeted: boolean,
  isGrouped: boolean,
  groupCount: number
): {title: string; body: string} {
  const isPreMatch = minute === 0;

  // Grouped notification (multiple friends posting)
  if (isGrouped && groupCount > 1) {
    return {
      title: "🔥 Your friends are bantering!",
      body: `${groupCount} friends posted for ${homeTeamName} vs ${awayTeamName}`,
    };
  }

  // Pre-match banter
  if (isPreMatch) {
    if (isTargeted) {
      return {
        title: `🎯 ${posterUsername} called you out!`,
        body: `Respond with your pre-match banter for ${homeTeamName} vs ${awayTeamName}`,
      };
    }
    return {
      title: `🔥 ${posterUsername} is hyping up!`,
      body: `Post your pre-match banter for ${homeTeamName} vs ${awayTeamName}`,
    };
  }

  // During match banter
  if (isTargeted) {
    return {
      title: `🎯 ${posterUsername} is coming for you!`,
      body: `${homeTeamName} ${score} ${awayTeamName} - Fire back!`,
    };
  }

  return {
    title: `🔥 ${posterUsername} posted banter!`,
    body: `${homeTeamName} ${score} ${awayTeamName} - Post your reaction!`,
  };
}

/**
 * Main Cloud Function: Triggered when a banter is created
 */
export const onBanterCreated = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .firestore
  .document("banterMoments/{banterId}")
  .onCreate(async (snapshot, context) => {
    const banterId = context.params.banterId;
    console.log(`\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━`);
    console.log(`📬 onBanterCreated triggered for: ${banterId}`);

    const db = admin.firestore();
    const banter = snapshot.data() as BanterDocument;

    // Extract banter data
    const {
      userId: posterId,
      username: posterUsername = "A friend",
      matchId,
      matchEventId,
      minute,
      score,
      targetFriendNames = [],
    } = banter;

    console.log(`   Poster: ${posterUsername} (${posterId})`);
    console.log(`   Match: ${matchId}, EventId: ${matchEventId || "none"}, Minute: ${minute}, Score: ${score}`);
    console.log(`   Targeted friends: ${targetFriendNames.join(", ") || "none"}`);

    // Fetch match data
    const matchDoc = await db.collection("matches").doc(matchId.toString()).get();
    if (!matchDoc.exists) {
      console.log(`❌ Match ${matchId} not found, skipping notifications`);
      return;
    }

    const matchData = matchDoc.data() as MatchData;
    const {homeTeamName, awayTeamName} = matchData;

    console.log(`   Match: ${homeTeamName} vs ${awayTeamName}`);

    // Get poster's friends
    const friendIds = await getFriendIds(db, posterId);
    console.log(`   Found ${friendIds.length} friends`);

    if (friendIds.length === 0) {
      console.log(`   No friends to notify`);
      return;
    }

    // Fetch friend profiles and filter
    const notificationsToSend: {
      userId: string;
      fcmToken: string;
      isTargeted: boolean;
      username: string;
    }[] = [];

    for (const friendId of friendIds) {
      const friendDoc = await db.collection("users").doc(friendId).get();
      if (!friendDoc.exists) continue;

      const friendProfile = friendDoc.data() as UserProfile;

      // Skip if no FCM token
      if (!friendProfile.fcmToken) {
        console.log(`   ⏭️ ${friendProfile.username || friendId} has no FCM token`);
        continue;
      }

      // Check if friend is targeted
      const isTargeted = targetFriendNames.includes(friendProfile.username);

      // Check if friend has connection to match (their team is playing)
      const hasConnection = hasMatchConnection(
        friendProfile,
        homeTeamName,
        awayTeamName
      );

      // Check notification level (default to 2 = Extended)
      const notificationLevel = friendProfile.notificationLevel || 2;
      
      // Level 1 = Essential: Your team, friends' teams, @mentions
      //   - Includes prematch banters from friends if user has connection to match
      // Level 2 = Extended: Essential + rivals and liked teams
      
      // For Level 1: Allow if tagged OR if they have a connection to the match
      // (This means a friend posted about a game the user cares about)
      if (notificationLevel === 1 && !isTargeted && !hasConnection) {
        console.log(`   ⏭️ ${friendProfile.username} has Essential notifications & no match connection`);
        continue;
      }

      // For any level: Must have connection or be targeted
      if (!isTargeted && !hasConnection) {
        console.log(`   ⏭️ ${friendProfile.username} has no connection to match`);
        continue;
      }

      // Check deduplication
      const dedupResult = await shouldSendNotification(
        db,
        friendId,
        matchId,
        posterId
      );

      if (!dedupResult.shouldSend) {
        continue;
      }

      notificationsToSend.push({
        userId: friendId,
        fcmToken: friendProfile.fcmToken,
        isTargeted,
        username: friendProfile.username,
      });

      console.log(`   ✅ Will notify ${friendProfile.username} (targeted: ${isTargeted}, connection: ${hasConnection})`);
    }

    console.log(`   Sending ${notificationsToSend.length} notifications`);

    if (notificationsToSend.length === 0) {
      console.log(`   No notifications to send after filtering`);
      return;
    }

    // Send notifications
    const messages: admin.messaging.Message[] = [];
    const userIdMap: string[] = [];

    for (const recipient of notificationsToSend) {
      // Check if this is grouped
      const dedupRef = db.collection("banterNotifications")
        .doc(recipient.userId)
        .collection("matches")
        .doc(matchId.toString());

      const dedupDoc = await dedupRef.get();
      const existingCount = dedupDoc.exists ?
        (dedupDoc.data() as NotificationRecord).notificationCount : 0;

      const {title, body} = buildNotificationContent(
        posterUsername,
        homeTeamName,
        awayTeamName,
        score,
        minute,
        recipient.isTargeted,
        existingCount > 0,
        existingCount + 1
      );

      // Include event info so responders' banters go to the same moment
      const eventId = banter.matchEventId || "";
      const eventMinute = minute.toString();
      
      messages.push({
        token: recipient.fcmToken,
        notification: {
          title,
          body,
        },
        data: {
          type: "friendBanter",
          banterId,
          matchId: matchId.toString(),
          posterId,
          posterUsername,
          homeTeam: homeTeamName,
          awayTeam: awayTeamName,
          eventId: eventId,                     // Include event ID for moment grouping
          minute: eventMinute,                   // Include minute for proper moment grouping  
          score: score,                          // Include score for context
          openCamera: "true",                    // Deep link to camera
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              category: "FRIEND_BANTER",
            },
          },
        },
      });

      userIdMap.push(recipient.userId);
    }

    // Send in batches
    const batchSize = 500;
    let successCount = 0;
    let failureCount = 0;

    for (let i = 0; i < messages.length; i += batchSize) {
      const batch = messages.slice(i, i + batchSize);
      const batchUserIds = userIdMap.slice(i, i + batchSize);

      try {
        const response = await admin.messaging().sendEach(batch);
        successCount += response.successCount;
        failureCount += response.failureCount;

        // Process responses and record notifications
        for (let j = 0; j < response.responses.length; j++) {
          const resp = response.responses[j];
          const recipientId = batchUserIds[j];

          if (resp.success) {
            console.log(`   ✅ Sent to ${recipientId}`);
            // Record the notification
            await recordNotification(db, recipientId, matchId, posterId);
          } else {
            console.log(`   ❌ Failed to send to ${recipientId}: ${resp.error?.message}`);

            // Remove invalid FCM tokens
            if (resp.error?.code === "messaging/invalid-registration-token" ||
                resp.error?.code === "messaging/registration-token-not-registered") {
              await db.collection("users").doc(recipientId).update({
                fcmToken: admin.firestore.FieldValue.delete(),
              }).catch((err) => console.log(`Failed to remove invalid token: ${err}`));
            }
          }
        }
      } catch (error) {
        console.error(`   ❌ Batch send error: ${error}`);
        failureCount += batch.length;
      }
    }

    console.log(`✅ Friend banter notifications: ${successCount} sent, ${failureCount} failed`);
    console.log(`━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n`);
  });

