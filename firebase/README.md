# Firebase Cloud Functions for Banter

This directory contains Firebase Cloud Functions that centralize Premier League match data syncing from API-Football to Firestore.

## Architecture

```
API-Football API (v3.football.api-sports.io)
            ↓
Firebase Cloud Functions (TypeScript)
            ↓
Firestore Database (matches, liveMatches collections)
            ↓
iOS App (real-time listeners)
```

## Setup

### 1. Prerequisites

- Node.js 18+ installed
- Firebase CLI installed (`npm install -g firebase-tools`)
- Firebase project created (should already exist from iOS setup)
- Blaze (pay-as-you-go) plan enabled in Firebase Console

### 2. Configure API Key

Set your API-Football key as a Firebase environment variable:

```bash
cd firebase/functions
firebase functions:config:set apifootball.key="YOUR_API_FOOTBALL_KEY_HERE"
```

Replace `YOUR_API_FOOTBALL_KEY_HERE` with your actual API key from APISecrets.swift.

### 3. Deploy Functions

```bash
# Login to Firebase (if not already logged in)
firebase login

# Deploy all functions
firebase deploy --only functions

# Or deploy individual functions
firebase deploy --only functions:syncAllFixturesScheduled
firebase deploy --only functions:updateLiveMatchesScheduled
firebase deploy --only functions:manualSyncFixtures
firebase deploy --only functions:manualUpdateLive
firebase deploy --only functions:getSyncStatus
```

### 4. Deploy Firestore Rules & Indexes

```bash
# Deploy security rules
firebase deploy --only firestore:rules

# Deploy indexes
firebase deploy --only firestore:indexes
```

## Functions

### Scheduled Functions

#### `syncAllFixturesScheduled`
- **Schedule**: Daily at 3:00 AM UTC (cron: `0 3 * * *`)
- **Purpose**: Syncs all Premier League fixtures for the season
- **API Calls**: 1 per day
- **Timeout**: 9 minutes
- **Memory**: 512MB

#### `updateLiveMatchesScheduled`
- **Schedule**: Every minute between 12 PM - 11 PM UTC (cron: `* 12-22 * * *`)
- **Purpose**: Updates live match scores during match hours
- **API Calls**: ~660 per day (11 hours × 60 minutes)
- **Timeout**: 60 seconds
- **Memory**: 256MB

### HTTP Functions

#### `manualSyncFixtures`
- **URL**: `https://[region]-[project-id].cloudfunctions.net/manualSyncFixtures`
- **Method**: POST
- **Purpose**: Manually trigger a full fixture sync

Example:
```bash
curl -X POST https://us-central1-your-project.cloudfunctions.net/manualSyncFixtures
```

#### `manualUpdateLive`
- **URL**: `https://[region]-[project-id].cloudfunctions.net/manualUpdateLive`
- **Method**: POST
- **Purpose**: Manually trigger a live match update

Example:
```bash
curl -X POST https://us-central1-your-project.cloudfunctions.net/manualUpdateLive
```

#### `getSyncStatus`
- **URL**: `https://[region]-[project-id].cloudfunctions.net/getSyncStatus`
- **Method**: GET
- **Purpose**: Check sync status and last update times

Example:
```bash
curl https://us-central1-your-project.cloudfunctions.net/getSyncStatus
```

## Firestore Collections

### `matches/{matchId}`
Stores all Premier League fixtures (past, present, future).

**Fields:**
- `id` (number) - Match ID
- `fixtureId` (number) - API-Football fixture ID
- `timestamp` (number) - Unix timestamp
- `date` (string) - ISO date string
- `status` (string) - Match status (NS, LIVE, FT, etc.)
- `statusLong` (string) - Full status description
- `elapsed` (number|null) - Minutes elapsed
- `homeTeamId`, `homeTeamName`, `homeTeamLogo` (number, string, string)
- `awayTeamId`, `awayTeamName`, `awayTeamLogo` (number, string, string)
- `homeGoals`, `awayGoals` (number|null)
- `leagueId`, `leagueName`, `season` (number, string, number)
- `venueName`, `venueCity` (string|null)
- `lastUpdated` (number) - Last update timestamp

### `liveMatches/{matchId}`
Stores currently live matches with real-time updates.

**Same structure as `matches` collection**, updated every minute during match hours.

### `metadata/syncStatus`
Tracks sync metadata.

**Fields:**
- `lastFixtureSync` (number) - Last full fixture sync timestamp
- `lastLiveSync` (number) - Last live match update timestamp
- `currentSeason` (number) - Current season year
- `totalMatches` (number) - Total matches synced
- `lastError` (string|null) - Last error message

## Development

### Local Testing

```bash
cd functions

# Install dependencies
npm install

# Build TypeScript
npm run build

# Run emulators
npm run serve
```

### View Logs

```bash
# Real-time logs
firebase functions:log

# Follow logs
firebase functions:log --only syncAllFixturesScheduled

# Specific time range
firebase functions:log --since 2h
```

## Cost Estimates (Blaze Plan)

Based on typical usage:

**Cloud Functions Invocations:**
- Daily fixture sync: 30/month = ~$0.01
- Live updates: 660/day × 30 = ~19,800/month = ~$0.50

**Firestore Operations:**
- Fixture writes: 380 matches/day = ~$0.02/month
- Live match writes: ~40,000/month = ~$5/month
- User reads: Depends on user count (first 50K/day free)

**Total Estimated Cost: $5-10/month** 

(vs. 100 API calls/day/user on old architecture = unsustainable)

## Monitoring

View function performance in Firebase Console:
1. Go to **Functions** tab
2. Click on a function to see logs, metrics, and health
3. Set up alerts for errors or high costs

## Troubleshooting

### Functions not deploying
```bash
# Check you're logged in
firebase login

# Check project is selected
firebase use --add
```

### API key not set
```bash
# Set the key
firebase functions:config:set apifootball.key="YOUR_KEY"

# Verify it's set
firebase functions:config:get
```

### TypeScript errors
```bash
cd functions
npm run build
# Fix any errors shown
```

### View function errors
```bash
firebase functions:log --only functionName
```

## Security

- API key is stored in Firebase environment config (not in code)
- Firestore rules prevent clients from writing to match collections
- Only Cloud Functions can write match data
- Users can only read match data when authenticated

## Next Steps

1. ✅ Deploy functions
2. ✅ Run manual sync to populate Firestore
3. ✅ Verify data in Firestore console
4. ✅ Test iOS app reads from Firestore
5. ✅ Monitor function logs and costs
6. ⚠️ Set up budget alerts in Firebase Console

