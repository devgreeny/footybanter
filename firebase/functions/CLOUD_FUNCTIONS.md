# Banter Cloud Functions Documentation

This document describes all Firebase Cloud Functions used by the Banter app, including their triggers, schedules, and purposes.

---

## Table of Contents

1. [Scheduled Functions](#scheduled-functions)
2. [Firestore Trigger Functions](#firestore-trigger-functions)
3. [HTTP Functions (Manual Triggers)](#http-functions-manual-triggers)
4. [Helper Modules](#helper-modules)

---

## Scheduled Functions

These functions run automatically on a schedule using Cloud Scheduler.

### `syncAllFixturesScheduled`

| Property | Value |
|----------|-------|
| **Schedule** | `0 3 * * *` (Daily at 3:00 AM UTC) |
| **Timeout** | 9 minutes |
| **Memory** | 512 MB |

**What it does:**
- Fetches all fixtures from API-Football for tracked leagues
- Syncs the entire season schedule to Firestore `matches` collection
- Updates sync metadata in `metadata/syncStatus`

**Tracked Leagues:**
- Premier League (ID: 39)
- La Liga (ID: 140)
- Serie A (ID: 135)
- Bundesliga (ID: 78)
- Ligue 1 (ID: 61)
- Championship (ID: 40)
- UEFA Champions League (ID: 2)

---

### `updateLiveMatchesScheduled`

| Property | Value |
|----------|-------|
| **Schedule** | `* 12-23,0 * * *` (Every minute, 12 PM - 1 AM UTC) |
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**What it does:**
1. Checks for "stuck" live matches and updates their status
2. Fetches currently live matches from all tracked leagues
3. Updates `liveMatches` collection with real-time data
4. Updates main `matches` collection with current scores
5. Parses match events (goals, cards, etc.) and saves to `matchEvents`
6. Sends push notifications for goals and red cards
7. Fetches and saves match statistics to `matchStatistics`
8. Cleans up finished matches from `liveMatches` collection

**Match Hours:** 12 PM UTC - 1 AM UTC (covers 7 AM - 8 PM EST)

---

### `autoFinalizeStaleMatchesScheduled`

| Property | Value |
|----------|-------|
| **Schedule** | `0 */3 * * *` (Every 3 hours) |
| **Timeout** | 120 seconds |
| **Memory** | 256 MB |

**What it does:**
- Acts as a safety net for matches that may have been missed
- Finds matches that started 5+ hours ago but still show as "live"
- Fetches their actual status from API and updates Firestore
- Removes stale entries from `liveMatches` collection

---

### `updateAllStandings`

| Property | Value |
|----------|-------|
| **Schedule** | `every sunday 00:00` (Weekly at midnight UTC) |
| **Timeout** | Default |
| **Memory** | Default |

**What it does:**
1. Fetches current standings for all major leagues from API-Football
2. Calculates "race" classifications using statistical analysis:
   - **Title Race**: Teams with points ≥ mean + stddev (or top 3)
   - **Top 4 Race**: Teams between mean and title threshold
   - **Middle of Pack**: Safe teams not competing
   - **Relegation Battle**: Teams ≤ mean - stddev (or bottom 3, or within 3 pts of safety)
3. Detects race changes (team entering/leaving a race)
4. Sends push notifications to users whose team's race status changed
5. Saves standings to `leagueStandings` collection

**Leagues Updated:**
- Premier League, La Liga, Serie A, Bundesliga, Ligue 1, Championship

---

## Firestore Trigger Functions

These functions trigger automatically when documents are created/updated in Firestore.

### `onBanterCreated`

| Property | Value |
|----------|-------|
| **Trigger** | `onCreate` on `banterMoments/{banterId}` |
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**What it does:**
1. Fires when a user posts banter
2. Finds the poster's friends who have a connection to the match (via main team, liked teams, or hated teams)
3. Respects user notification preferences:
   - Level 1 (Essential): Only @mentioned users
   - Level 2 (Friends & Team): Friends connected to match
   - Level 3 (All): All friends
4. Applies deduplication:
   - Max 3 notifications per match per user
   - 5-minute grouping window for multiple posts
   - No repeat notifications from same poster
5. Sends FCM push notifications with contextual messages

---

### `onGameThreadMessage`

| Property | Value |
|----------|-------|
| **Trigger** | `onCreate` on `gameThreads/{matchId}/messages/{messageId}` |
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**What it does:**
1. Fires when a message is posted to a game thread
2. Extracts @mentioned users from the message
3. Sends push notifications to mentioned users
4. Rate limits: Won't spam same user for same thread within 5 minutes
5. Records notification history in `threadMentionNotifications`

---

### `onMomentComment`

| Property | Value |
|----------|-------|
| **Trigger** | `onCreate` on `momentComments/{commentId}` |
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**What it does:**
1. Fires when a comment is posted on a moment
2. Extracts @mentioned usernames from the comment
3. Looks up mentioned users and sends push notifications
4. Rate limits: 5-minute cooldown per user per moment
5. Records history in `commentMentionNotifications`

---

## HTTP Functions (Manual Triggers)

These functions can be called via HTTP requests for manual operations or testing.

### `manualSyncFixtures`

| Method | POST |
|--------|------|
| **Timeout** | 9 minutes |
| **Memory** | 512 MB |

**Usage:** Manually trigger a full fixture sync (same as scheduled sync)

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/manualSyncFixtures
```

---

### `manualUpdateLive`

| Method | POST |
|--------|------|
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**Usage:** Manually update live matches (bypasses match hours check)

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/manualUpdateLive
```

---

### `getSyncStatus`

| Method | GET |
|--------|-----|

**Usage:** Check the current sync status and last sync times

```bash
curl https://[region]-[project].cloudfunctions.net/getSyncStatus
```

**Response:**
```json
{
  "success": true,
  "data": {
    "lastFixtureSync": 1702800000000,
    "lastLiveSync": 1702850000000,
    "totalMatches": 380,
    "lastError": null
  }
}
```

---

### `updateStandingsManual`

| Method | POST/GET |
|--------|----------|

**Usage:** Manually trigger standings update for all leagues

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/updateStandingsManual
```

---

### `syncAllStatsAndEventsManual`

| Method | POST |
|--------|------|
| **Timeout** | 9 minutes |
| **Memory** | 512 MB |

**Usage:** Backfill statistics AND events for all finished matches this season

⚠️ **Warning:** Uses 2 API calls per match (stats + fixture). Use sparingly!

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/syncAllStatsAndEventsManual
```

---

### `syncAllStatsManual`

| Method | POST |
|--------|------|
| **Timeout** | 9 minutes |
| **Memory** | 512 MB |

**Usage:** Legacy endpoint - now calls `syncAllStatsAndEvents`

---

### `syncMatchStatsManual`

| Method | POST |
|--------|------|

**Usage:** Sync statistics for a specific match

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/syncMatchStatsManual \
  -H "Content-Type: application/json" \
  -d '{"matchId": 12345}'
```

---

### `cleanupDuplicatesManual`

| Method | POST |
|--------|------|
| **Timeout** | 9 minutes |
| **Memory** | 512 MB |

**Usage:** Remove duplicate match events from Firestore

```bash
# Clean all matches from last 7 days
curl -X POST https://[region]-[project].cloudfunctions.net/cleanupDuplicatesManual \
  -H "Content-Type: application/json" \
  -d '{"daysBack": 7}'

# Clean a specific match
curl -X POST https://[region]-[project].cloudfunctions.net/cleanupDuplicatesManual \
  -H "Content-Type: application/json" \
  -d '{"matchId": 12345}'
```

---

### `createTestEvent`

| Method | POST |
|--------|------|

**Usage:** Create a test match event for testing notifications

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/createTestEvent \
  -H "Content-Type: application/json" \
  -d '{
    "matchId": 123456,
    "eventType": "goal",
    "teamName": "Arsenal",
    "player": "Bukayo Saka",
    "minute": 45,
    "homeScore": 1,
    "awayScore": 0
  }'
```

---

### `sendTestNotification`

| Method | POST |
|--------|------|
| **Timeout** | 60 seconds |
| **Memory** | 256 MB |

**Usage:** Send a test push notification for a team

```bash
curl -X POST https://[region]-[project].cloudfunctions.net/sendTestNotification \
  -H "Content-Type: application/json" \
  -d '{"teamName": "Arsenal"}'
```

---

## Helper Modules

### `apiFootball.ts`
API wrapper for API-Football endpoints (fixtures, live matches, standings)

### `parseEvents.ts`
Parses match events (goals, cards, substitutions) from API response and saves to Firestore

### `sendNotifications.ts`
Handles FCM push notifications for match events:
- Only sends for **goals** and **red cards**
- Respects user notification level settings
- Deduplicates by score state (prevents duplicate goal notifications)
- Enforces daily notification cap (20/day per user)

### `cleanupDuplicates.ts`
Utility functions to remove duplicate events caused by API sending same event twice

### `constants.ts`
Configuration for tracked leagues and match hours

### `types.ts`
TypeScript interfaces for API responses and Firestore documents

---

## Firestore Collections Used

| Collection | Description |
|------------|-------------|
| `matches` | All fixtures for the season |
| `liveMatches` | Currently live matches (real-time updates) |
| `matchEvents` | Goal, card, substitution events |
| `matchStatistics` | Team stats (possession, shots, etc.) |
| `leagueStandings` | Current league tables with race classifications |
| `banterMoments` | User-posted banter |
| `gameThreads/{matchId}/messages` | Live chat messages for each match |
| `momentComments` | Comments on banter moments |
| `users` | User profiles with FCM tokens |
| `friendships` | Friend relationships |
| `metadata/syncStatus` | Sync timestamps and status |
| `config/apiKeys` | API keys (API-Football) |
| `banterNotifications` | Dedup tracking for banter notifications |
| `threadMentionNotifications` | Dedup tracking for thread @mentions |
| `commentMentionNotifications` | Dedup tracking for comment @mentions |
| `userNotifications` | Score-state dedup and daily caps |

---

## API Usage Notes

- **API-Football** is the primary data source
- API key stored in `config/apiKeys` Firestore document
- Rate limiting: 250ms delay between batch requests
- Live match sync uses ~1 API call per minute during match hours
- Fixture sync uses ~7 API calls per day (one per league)

---

## Notification Types

| Type | Trigger | Recipients |
|------|---------|------------|
| `goal` | Goal scored | Users who support/hate the teams |
| `redCard` | Red card shown | Users who support/hate the teams |
| `friendBanter` | Friend posts banter | Friends connected to match |
| `gameThreadMention` | @mentioned in thread | Mentioned user |
| `momentCommentMention` | @mentioned in comment | Mentioned user |
| `race_change` | Team enters/leaves race | Users who support that team |
