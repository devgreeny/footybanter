# Debugging & Testing Push Notifications

## Quick Diagnostic Checklist

### 1. Check User Has FCM Token
```
Firestore → users → {userId}
```
Look for `fcmToken` field. If missing, the user hasn't granted notification permissions or the app hasn't registered.

### 2. Check User's Notification Settings
```
Firestore → users → {userId}
```
- `notificationLevel`: 1 (Essential only), 2 (Friends & Team), 3 (All)
- `mainTeam`: `{ id: 42, name: "Arsenal" }` - required for match notifications

### 3. Check API Key is Set
```
Firestore → config → apiKeys
```
Must have `apiFootballKey` field with valid API-Football key.

---

## Testing Methods

### Method 1: Send Test Notification (Quickest)

```bash
curl -X POST https://us-central1-[PROJECT_ID].cloudfunctions.net/sendTestNotification \
  -H "Content-Type: application/json" \
  -d '{"teamName": "Arsenal"}'
```

This:
1. Creates a fake goal event for Arsenal
2. Finds all users who support Arsenal
3. Sends FCM push notifications
4. Returns success/failure info

**Check the response** - it will tell you if notifications were sent.

---

### Method 2: Create Test Event (Full Flow)

```bash
curl -X POST https://us-central1-[PROJECT_ID].cloudfunctions.net/createTestEvent \
  -H "Content-Type: application/json" \
  -d '{
    "matchId": 9999999,
    "eventType": "goal",
    "teamId": 42,
    "teamName": "Arsenal",
    "player": "Bukayo Saka",
    "assist": "Martin Ødegaard",
    "minute": 67,
    "homeScore": 2,
    "awayScore": 1,
    "detail": "Normal Goal"
  }'
```

This creates a real event in Firestore and triggers the notification flow.

---

### Method 3: Trigger Live Match Update

```bash
curl -X POST https://us-central1-[PROJECT_ID].cloudfunctions.net/manualUpdateLive
```

This runs the full live match sync:
1. Fetches live matches from API
2. Parses events
3. Sends notifications for new goals/cards

---

## Viewing Logs

### Firebase CLI
```bash
# All function logs
firebase functions:log

# Specific function
firebase functions:log --only sendTestNotification

# Real-time streaming
firebase functions:log --follow

# Last 100 lines
firebase functions:log -n 100
```

### Firebase Console
1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your project
3. Functions → Logs
4. Filter by function name or search for keywords like "📲" or "✅"

---

## Common Issues & Fixes

### Issue: "No users with tokens"
**Cause:** No users have FCM tokens registered.
**Fix:** 
1. Open the app on a real device
2. Accept notification permissions
3. Check Firestore `users/{userId}` for `fcmToken`

### Issue: "User already notified for this score"
**Cause:** Deduplication is working - same score notification already sent.
**Fix:** Clear the dedup record:
```
Firestore → userNotifications → {userId} → scores → DELETE the score doc
```

### Issue: "User over daily notification cap"
**Cause:** User hit 20 notifications/day limit.
**Fix:** Clear daily count:
```
Firestore → userNotifications → {userId} → dailyCounts → DELETE today's doc
```

### Issue: "User has Essential only notifications"
**Cause:** User's `notificationLevel` is 1 (only @mentions).
**Fix:** Update to 2 or 3 in Firestore:
```
Firestore → users → {userId} → notificationLevel: 2
```

### Issue: "User has no connection to match"
**Cause:** User's `mainTeam` doesn't match either team in the event.
**Fix:** Ensure user has correct team set:
```
Firestore → users → {userId} → mainTeam: { id: 42, name: "Arsenal" }
```

### Issue: Invalid FCM Token
**Cause:** Token expired or device uninstalled app.
**Fix:** The function automatically removes invalid tokens. User needs to reopen app.

---

## Dedup Collections to Clear for Re-testing

If notifications aren't sending because of dedup, clear these:

| Collection Path | Purpose |
|-----------------|---------|
| `userNotifications/{userId}/scores/{scoreKey}` | Score-state dedup (goals) |
| `userNotifications/{userId}/dailyCounts/{date}` | Daily cap counter |
| `banterNotifications/{userId}/matches/{matchId}` | Banter notification dedup |
| `threadMentionNotifications/{userId}/matches/{matchId}` | Thread @mention dedup |
| `commentMentionNotifications/{userId}/moments/{momentId}` | Comment @mention dedup |

---

## Test Scenarios

### Test Goal Notification
1. Ensure your user has:
   - Valid `fcmToken`
   - `mainTeam.name` = "Arsenal"
   - `notificationLevel` = 2 or 3
2. Run:
```bash
curl -X POST https://us-central1-[PROJECT].cloudfunctions.net/sendTestNotification \
  -d '{"teamName": "Arsenal"}'
```
3. Check device for notification
4. Check logs for success/failure

### Test Red Card Notification
```bash
curl -X POST https://us-central1-[PROJECT].cloudfunctions.net/createTestEvent \
  -d '{
    "matchId": 8888888,
    "eventType": "card",
    "teamName": "Arsenal",
    "player": "Gabriel",
    "minute": 55,
    "homeScore": 1,
    "awayScore": 1,
    "detail": "Red Card"
  }'
```

### Test Friend Banter Notification
1. Post banter via the app
2. Check logs for `onBanterCreated` function
3. Look for friend matching and notification sending

---

## Log Keywords to Search

| Keyword | Meaning |
|---------|---------|
| `📲 Processing event` | Notification processing started |
| `👥 X users with tokens` | Found users to potentially notify |
| `⏭️` | Skipped (dedup, no connection, level filter) |
| `📤 Sending X notifications` | About to send |
| `✅ Sent: X success` | Successfully sent |
| `❌` | Error occurred |

---

## Firebase Emulator (Local Testing)

For local development without hitting production:

```bash
cd firebase/functions

# Start emulators
firebase emulators:start --only functions,firestore

# In another terminal, call local function
curl -X POST http://localhost:5001/[PROJECT]/us-central1/sendTestNotification \
  -H "Content-Type: application/json" \
  -d '{"teamName": "Arsenal"}'
```

Note: FCM won't actually send in emulator, but you can see the logic execute.

