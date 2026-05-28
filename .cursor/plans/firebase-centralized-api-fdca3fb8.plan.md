<!-- fdca3fb8-dd60-4aee-95b7-1c0b0ffe0102 56904e9f-a886-4e02-a374-6214a98a11e1 -->
# Server Notifications and Hatewatch System

## Overview

Fix notification spam by moving to server-side only notifications, improve hatewatch logic to include only main rivals plus dynamic race-based rivals, and add meteor game detection for when two hatewatches play each other.

## Issue 1: Stop Notification Spam - Server-Side Only

### Problem

When app opens after being closed, iOS `LiveMatchMonitor` processes all recent match events and sends local notifications for each one, causing notification spam from the past few days.

### Solution

Remove local notification logic from iOS app entirely. Cloud Functions will handle all notifications via FCM, with per-user tracking in Firestore to prevent duplicates.

### Changes Required

**1. Update Firestore Schema**

- Add `userNotifications` collection to track which events each user has been notified about
- Structure: `/userNotifications/{userId}/events/{eventId}` with timestamp
- This prevents re-notifying users for old events

**2. Update Cloud Functions (`firebase/functions/src/sendNotifications.ts`)**

- Before sending notification, check if user was already notified for this event
- Write to `userNotifications/{userId}/events/{eventId}` after sending
- Skip users who already have this eventId in their notifications collection

**3. Remove iOS Local Notifications (`Banter/Services/LiveMatchMonitor.swift`)**

- Remove `handleNewEvent()` method (lines 255-276)
- Remove `sendEventNotification()` method (lines 278-314)
- Remove `notifiedEvents` set tracking (line 25)
- Keep `startMonitoring()` and real-time listeners for UI updates only
- Remove all `UNUserNotificationCenter` notification sending code

**4. Keep FCM Token Registration (`Banter/BanterApp.swift`)**

- Existing `AppDelegate` FCM token saving is correct - no changes needed
- This ensures users receive server-side push notifications

## Issue 2: Improve Hatewatch Logic

### Problem

Current rival definitions are too broad (5-10 teams per team). Need to focus on main/fierce rivals only, plus add dynamic rivals based on league standings (title race, CL race, relegation battle).

### Solution

Redefine rivals to include only fierce rivalries from [Wikipedia](https://en.wikipedia.org/wiki/List_of_association_football_rivalries_in_the_United_Kingdom), plus add dynamic "race-based rivals" (teams competing for same objectives).

### Changes Required

**1. Update iOS Rival Definitions (`Banter/Services/RivalManager.swift`)**

Update `premierLeagueRivals` dictionary (lines 17-49) to include only main rivals:

```swift
private let premierLeagueRivals: [String: [String]] = [
    // North London Derby (eternal derby)
    "Arsenal": ["Tottenham"],
    "Tottenham": ["Arsenal"],
    
    // Northwest Derby (eternal derby)
    "Liverpool": ["Manchester United", "Everton"],
    "Manchester United": ["Liverpool", "Manchester City"],
    "Manchester City": ["Manchester United"],
    "Everton": ["Liverpool"],
    
    // London Rivalries (eternal derbies)
    "Chelsea": ["Arsenal", "Tottenham"],
    
    // Other fierce rivalries
    "Newcastle": ["Sunderland"],
    "Sunderland": ["Newcastle"],
    "Leeds": ["Manchester United"],
    "West Ham": ["Tottenham"],
    
    // Add others as needed from Wikipedia's "Eternal derbies" section
]
```

**2. Add Dynamic Race-Based Rival Detection (`Banter/Services/RivalManager.swift`)**

Add new method to detect race-based rivals:

```swift
func getRaceBasedRivals(for team: Team, in standings: [Team]) -> [String] {
    // Title race: teams within 6 points of each other in top 4
    // Champions League race: teams competing for positions 1-4
    // Europa League race: positions 5-7
    // Conference League race: position 7
    // Relegation battle: bottom 5 teams
    
    // Returns team names that are competing for same objective
}
```

Add league standings fetch capability (will need standings API endpoint or Firestore cache).

**3. Update Cloud Functions Rival Definitions (`firebase/functions/src/sendNotifications.ts`)**

Update `getAutomaticRivals()` function (lines 156-178) to match iOS definitions. Keep it in sync with iOS.

**4. Add Meteor Game Detection**

In both iOS (`RivalManager.swift`) and Cloud Functions (`sendNotifications.ts`):

Add method to detect when two hatewatches are playing:

```swift
func isMeteorGame(match: Match, userTeam: String, customRivals: [String]) -> Bool {
    let allRivals = Set(getRivals(for: userTeam) + customRivals)
    let homeTeam = match.teams.home.name
    let awayTeam = match.teams.away.name
    
    return allRivals.contains(homeTeam) && allRivals.contains(awayTeam)
}
```

Update notification title in Cloud Functions:

```typescript
function getNotificationTitle(event: MatchEvent, isMeteorGame: bool): string {
  if (isMeteorGame) {
    return "☄️ Root for a Meteor!";
  }
  // ... existing logic
}
```

**5. Add Custom Hatewatches UI (`Banter/Views/Auth/SimpleOnboardingView.swift`)**

Add section to team selection screen for adding custom hatewatches:

- Search/select additional teams to hatewatch
- Store in UserPreferences and sync to Firestore
- Display selected custom hatewatches with ability to remove

Update `UserPreferences.swift` to include:

```swift
@Published var customRivals: [String] = []
```

## Issue 3: Additional Improvements

**1. Verify Feed Fix from Previous Session**

- The timestamp parsing fix in `BanterMoment.swift` (added Firestore Timestamp support) should be tested
- If feed still shows 0 banters, add additional debug logging

**2. Update Firestore Indexes**

Add index for `userNotifications` queries:

```json
{
  "collectionGroup": "events",
  "queryScope": "COLLECTION",
  "fields": [
    { "fieldPath": "userId", "order": "ASCENDING" },
    { "fieldPath": "timestamp", "order": "DESCENDING" }
  ]
}
```

**3. Update Firestore Security Rules**

Add rules for `userNotifications` collection:

```
match /userNotifications/{userId}/events/{eventId} {
  allow read, write: if request.auth.uid == userId;
}
```

## Files to Modify

### iOS App (4 files)

1. `Banter/Services/LiveMatchMonitor.swift` - Remove local notification logic
2. `Banter/Services/RivalManager.swift` - Update rival definitions, add race-based detection, add meteor game detection
3. `Banter/Services/UserPreferences.swift` - Add customRivals property
4. `Banter/Views/Auth/SimpleOnboardingView.swift` - Add custom hatewatch selection UI

### Firebase (4 files)

1. `firebase/functions/src/sendNotifications.ts` - Add Firestore notification tracking, update rival definitions, add meteor game detection
2. `firebase/firestore.rules` - Add userNotifications security rules
3. `firebase/firestore.indexes.json` - Add userNotifications index
4. Deploy Cloud Functions with updated logic

## Testing Checklist

1. Deploy Cloud Functions with notification tracking
2. Build and run iOS app on device
3. Ensure no local notifications are sent when app opens
4. Trigger a test match event via Cloud Functions
5. Verify FCM notification is received
6. Verify no duplicate notifications for same event
7. Test meteor game detection with two rival teams
8. Test custom hatewatch selection in onboarding

## Notes

- League standings data will be needed for race-based rivals (can be added in follow-up if API endpoint exists)
- Notification preferences (granular control) can be added later in settings
- For now, all match events will trigger notifications for relevant users

### To-dos

- [x] Update BanterMoment model with composite URL, timing, and retake fields
- [x] Create DualCameraManager with AVCaptureMultiCamSession for simultaneous capture
- [x] Implement image compositing with rounded rectangle PIP overlay
- [x] Add FirebaseStorageManager method to upload composite + originals
- [x] Replace BanterCameraView sequential capture with simultaneous + timing badges
- [x] Update BanterManager.postBanter with timing calculation and composite upload
- [x] Update Firebase Storage rules for composite images
- [x] Add fallback for devices without multi-cam support