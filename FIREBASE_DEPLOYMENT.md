# Firebase Deployment Guide

## 🔥 What Needs to be Deployed

You've added new features that require Firebase updates:

1. **Firestore Security Rules** - Added permissions for votes & comments
2. **Firestore Indexes** - Added indexes for new queries
3. **(Optional) Cloud Functions** - No changes needed for basic functionality

---

## ⚡ Quick Deployment (5 minutes)

### Step 1: Deploy Firestore Rules & Indexes

```bash
cd /Users/noah/Desktop/FootyBanter/firebase
firebase deploy --only firestore
```

This will deploy:
- ✅ Updated security rules (votes & comments permissions)
- ✅ New indexes (visibility, votes, comments queries)

**Wait time:** 2-5 minutes for indexes to build

---

## 📋 What Was Added

### Security Rules (`firestore.rules`)

**New Collections:**
- `votes` - Users can create/delete their own votes
- `comments` - Users can create/edit/delete their own comments
- `banterMoments` - Updated to allow vote count updates

### Indexes (`firestore.indexes.json`)

**New Indexes:**
1. `banterMoments` by `visibility` + `timestamp` (for public feed)
2. `votes` by `banterId` + `timestamp` (for vote queries)
3. `votes` by `userId` + `timestamp` (for user vote queries)
4. `comments` by `banterId` + `timestamp` (for comment queries)
5. `comments` by `parentCommentId` + `timestamp` (for reply threads)

---

## 🔍 After Deployment

### Verify It Worked:

1. **Check Firestore Rules:**
   - Go to Firebase Console → Firestore → Rules
   - Should see updated rules with `votes` and `comments` sections

2. **Check Indexes:**
   - Go to Firebase Console → Firestore → Indexes
   - Should see new indexes building (takes 2-5 minutes)
   - Status will change from "Building" → "Enabled"

3. **Test the App:**
   - Friends feed should load ✓
   - Public feed should load ✓
   - Voting should work ✓
   - Comments should work ✓

---

## 🚨 Current Errors (Will Be Fixed After Deployment)

**Error 1: Missing Index**
```
The query requires an index...visibility + timestamp
```
→ Fixed by deploying indexes

**Error 2: Missing Permissions**
```
Missing or insufficient permissions (votes collection)
```
→ Fixed by deploying security rules

---

## 🛠️ Optional: Cloud Functions

The existing cloud functions don't need updates for basic voting/commenting to work.

**Current Functions (Still Working):**
- ✅ `syncFixtures` - Fetch match schedules
- ✅ `syncLiveMatches` - Update live match data
- ✅ `sendNotifications` - Send banter notifications
- ✅ `updateStandings` - Update league standings
- ✅ `autoFinalizeMatches` - Mark matches as finished

**Future Enhancement (Optional):**
You could add cloud functions for:
- Auto-calculating trending scores (vote decay over time)
- Sending notifications when someone comments on your banter
- Moderating public content
- Analytics/leaderboards

But these aren't required for the features to work!

---

## 📝 Deployment Commands

### Deploy Everything:
```bash
cd /Users/noah/Desktop/FootyBanter/firebase
firebase deploy
```

### Deploy Only Firestore (Faster):
```bash
cd /Users/noah/Desktop/FootyBanter/firebase
firebase deploy --only firestore
```

### Deploy Only Functions (If Needed Later):
```bash
cd /Users/noah/Desktop/FootyBanter/firebase
firebase deploy --only functions
```

---

## ⏱️ Timeline

1. **Run deploy command:** 30 seconds
2. **Rules deploy:** Instant
3. **Indexes build:** 2-5 minutes
4. **Total wait time:** ~5 minutes

---

## ✅ Checklist

- [ ] Navigate to `firebase` folder
- [ ] Run `firebase deploy --only firestore`
- [ ] Wait for indexes to build (check Firebase Console)
- [ ] Test the app - Friends and Public feeds should work
- [ ] Verify voting works
- [ ] Verify comments work

Once deployed, all the new features will work perfectly! 🚀

