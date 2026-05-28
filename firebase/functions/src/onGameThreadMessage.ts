/**
 * Cloud Function: onGameThreadMessage
 * Sends push notifications when users are @mentioned in a game thread
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";

interface GameThreadMessage {
  matchId: number;
  userId: string;
  username: string;
  content: string;
  timestamp: admin.firestore.Timestamp;
  mentionedUserIds: string[];
  mentionedUsernames: string[];
  userTeamId?: number;
  userTeamName?: string;
}

interface UserProfile {
  fcmToken?: string;
  username: string;
  mainTeam?: { id: number; name: string };
}

/**
 * Triggered when a new message is posted to a game thread
 * Sends notifications to @mentioned users
 */
export const onGameThreadMessage = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .firestore
  .document("gameThreads/{matchId}/messages/{messageId}")
  .onCreate(async (snapshot, context) => {
    const db = admin.firestore();
    const { matchId, messageId } = context.params;
    const message = snapshot.data() as GameThreadMessage;

    console.log(`💬 New game thread message: ${messageId} for match ${matchId}`);
    console.log(`   From: @${message.username}`);
    console.log(`   Mentioned: ${message.mentionedUsernames.join(", ") || "none"}`);

    // If no mentions, nothing to do
    if (!message.mentionedUserIds || message.mentionedUserIds.length === 0) {
      console.log("   No mentions, skipping notifications");
      return null;
    }

    // Fetch match info for notification context
    const matchDoc = await db.collection("matches").doc(matchId).get();
    const matchData = matchDoc.data();
    const matchDescription = matchData
      ? `${matchData.homeTeamName || "Home"} vs ${matchData.awayTeamName || "Away"}`
      : `Match ${matchId}`;

    // Rate limiting: Check if we've already notified this user recently for this thread
    const now = admin.firestore.Timestamp.now();
    const fiveMinutesAgo = new Date(now.toDate().getTime() - 5 * 60 * 1000);

    const notificationsToSend: Array<{
      token: string;
      title: string;
      body: string;
      data: { [key: string]: string };
    }> = [];

    // Process each mentioned user
    for (const mentionedUserId of message.mentionedUserIds) {
      // Don't notify yourself
      if (mentionedUserId === message.userId) {
        console.log(`   Skipping self-mention for ${mentionedUserId}`);
        continue;
      }

      // Fetch mentioned user's profile for FCM token
      const userDoc = await db.collection("users").doc(mentionedUserId).get();
      if (!userDoc.exists) {
        console.log(`   User ${mentionedUserId} not found`);
        continue;
      }

      const userProfile = userDoc.data() as UserProfile;
      if (!userProfile.fcmToken) {
        console.log(`   User ${mentionedUserId} has no FCM token`);
        continue;
      }

      // Rate limit check: Don't spam the same user for the same thread
      const dedupRef = db
        .collection("threadMentionNotifications")
        .doc(mentionedUserId)
        .collection("matches")
        .doc(matchId);

      const dedupDoc = await dedupRef.get();
      const dedupData = dedupDoc.data();

      if (dedupData?.lastNotifiedAt) {
        const lastNotified = dedupData.lastNotifiedAt.toDate();
        if (lastNotified > fiveMinutesAgo) {
          console.log(`   User ${mentionedUserId} was notified recently, skipping`);
          continue;
        }
      }

      // Build notification
      const notification = {
        token: userProfile.fcmToken,
        title: `💬 @${message.username} tagged you!`,
        body: `"${truncateMessage(message.content, 80)}" — ${matchDescription}`,
        data: {
          type: "gameThreadMention",
          matchId: matchId,
          messageId: messageId,
          senderId: message.userId,
          senderUsername: message.username,
        },
      };

      notificationsToSend.push(notification);

      // Update dedup record
      await dedupRef.set(
        {
          lastNotifiedAt: now,
          lastSenderId: message.userId,
          notificationCount: admin.firestore.FieldValue.increment(1),
        },
        { merge: true }
      );

      console.log(`   ✅ Queued notification for ${userProfile.username || mentionedUserId}`);
    }

    // Send all notifications
    if (notificationsToSend.length > 0) {
      const messages = notificationsToSend.map((notif) => ({
        token: notif.token,
        notification: {
          title: notif.title,
          body: notif.body,
        },
        data: notif.data,
        apns: {
          payload: {
            aps: {
              sound: "default",
              category: "GAME_THREAD_MENTION",
              badge: 1,
            },
          },
        },
      }));

      try {
        const response = await admin.messaging().sendEach(messages);
        console.log(
          `📤 Sent ${response.successCount} mention notifications, ${response.failureCount} failed`
        );

        // Log failures for debugging
        response.responses.forEach((resp, idx) => {
          if (!resp.success && resp.error) {
            console.error(`   Failed to send to user: ${resp.error.message}`);
          }
        });
      } catch (error) {
        console.error("❌ Failed to send notifications:", error);
      }
    }

    return null;
  });

/**
 * Truncate message for notification preview
 */
function truncateMessage(content: string, maxLength: number): string {
  // Remove @mentions for cleaner preview
  const cleanContent = content.replace(/@\w+/g, "").trim();

  if (cleanContent.length <= maxLength) {
    return cleanContent;
  }

  return cleanContent.substring(0, maxLength - 3) + "...";
}

