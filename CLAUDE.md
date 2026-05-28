# FootyBanter

Native iOS app — football fans send BeReal-style "banter" photos to friends supporting rival teams when their team concedes.

**Status:** Live beta, 20+ TestFlight users. Founded Nov 2025.

## Stack
- iOS: Swift, AVFoundation MultiCamSession (simultaneous dual-camera), Xcode
- Backend: Firebase Cloud Functions (TypeScript), Firestore
- Notifications: push triggered by live match events

## What it does
- Tracks live scores across 7 European leagues: Premier League, La Liga, Serie A, Bundesliga, Ligue 1, Championship, Champions League
- When a goal is scored, sends push notification to rival supporters
- User opens notification → dual camera captures reaction + what they're watching simultaneously
- Photo sent as "banter" to friends

## Key files
- `Banter/` — main Xcode project
- `Banter.xcodeproj/` — project config
- `firebase/` — Cloud Functions (TypeScript), score tracking, notification dispatch
- `package.json` — Firebase Functions dependencies

## Current state
- Beta launched to 20+ TestFlight users
- Firebase backend tracking live scores and triggering notifications
- Dual-camera working via AVFoundation MultiCamSession
