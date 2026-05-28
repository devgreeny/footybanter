/**
 * Cloud Function: onMomentComment
 * Sends push notifications when users are @mentioned in moment comments
 */

import * as functions from "firebase-functions";
import * as admin from "firebase-admin";

interface MomentComment {
  momentId: string;
  matchId: number;
  userId: string;
  username: string;
  content: string;
  mentionedUsernames: string[];
  timestamp: admin.firestore.Timestamp;
}

/**
 * Triggered when a new comment is posted to a moment
 * Sends notifications to @mentioned users
 */
export const onMomentComment = functions
  .runWith({
    timeoutSeconds: 60,
    memory: "256MB",
  })
  .firestore
  .document("momentComments/{commentId}")
  .onCreate(async (snapshot, context) => {
    const db = admin.firestore();
    const { commentId } = context.params;
    const comment = snapshot.data() as MomentComment;

    console.log(`💬 New moment comment: ${commentId}`);
    console.log(`   From: @${comment.username}`);
    console.log(`   Mentioned: ${comment.mentionedUsernames?.join(", ") || "none"}`);

    // If no mentions, nothing to do
    if (!comment.mentionedUsernames || comment.mentionedUsernames.length === 0) {
      console.log("   No mentions, skipping notifications");
      return null;
    }

    // Rate limiting check
    const now = admin.firestore.Timestamp.now();

    const notificationsToSend: Array<{
      token: string;
      userId: string;
      title: string;
      body: string;
      data: { [key: string]: string };
    }> = [];

    // Process each mentioned username
    for (const mentionedUsername of comment.mentionedUsernames) {
      // Find user by username
      const userQuery = await db.collection("users")
        .where("username", "==", mentionedUsername)
        .limit(1)
        .get();

      if (userQuery.empty) {
        console.log(`   User @${mentionedUsername} not found`);
        continue;
      }

      const userDoc = userQuery.docs[0];
      const mentionedUserId = userDoc.id;
      const userData = userDoc.data();

      // Don't notify yourself
      if (mentionedUserId === comment.userId) {
        console.log(`   Skipping self-mention for ${mentionedUserId}`);
        continue;
      }

      // Check FCM token
      if (!userData.fcmToken) {
        console.log(`   User ${mentionedUserId} has no FCM token`);
        continue;
      }

      // Rate limit: Don't spam same user for same moment
      const dedupRef = db
        .collection("commentMentionNotifications")
        .doc(mentionedUserId)
        .collection("moments")
        .doc(comment.momentId);

      const dedupDoc = await dedupRef.get();
      const dedupData = dedupDoc.data();

      if (dedupData?.lastNotifiedAt) {
        const fiveMinutesAgo = new Date(now.toDate().getTime() - 5 * 60 * 1000);
        const lastNotified = dedupData.lastNotifiedAt.toDate();
        if (lastNotified > fiveMinutesAgo) {
          console.log(`   User ${mentionedUserId} was notified recently, skipping`);
          continue;
        }
      }

      // Build notification
      const truncatedContent = comment.content.length > 60 
        ? comment.content.substring(0, 57) + "..." 
        : comment.content;

      notificationsToSend.push({
        token: userData.fcmToken,
        userId: mentionedUserId,
        title: `@${comment.username} tagged you`,
        body: truncatedContent,
        data: {
          type: "momentCommentMention",
          momentId: comment.momentId,
          matchId: comment.matchId.toString(),
          commentId: commentId,
          senderId: comment.userId,
          senderUsername: comment.username,
        },
      });

      // Update dedup record
      await dedupRef.set(
        {
          lastNotifiedAt: now,
          lastSenderId: comment.userId,
        },
        { merge: true }
      );

      console.log(`   Queued notification for @${mentionedUsername}`);
    }

    // Send notifications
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
              badge: 1,
            },
          },
        },
      }));

      try {
        const response = await admin.messaging().sendEach(messages);
        console.log(
          `📤 Sent ${response.successCount} comment mention notifications, ${response.failureCount} failed`
        );
      } catch (error) {
        console.error("Failed to send notifications:", error);
      }
    }

    return null;
  });

