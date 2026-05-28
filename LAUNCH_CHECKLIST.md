# 🚀 FootyBanter TestFlight External Beta - Launch Checklist

## Current Status: ✅ Build Uploaded!

---

## ✅ COMPLETED
- [x] App built and uploaded to App Store Connect
- [x] Privacy policy HTML created
- [x] App Store info prepared
- [x] Screenshot guide created

---

## 🎯 TO DO NOW (In Order)

### 1. Host Privacy Policy (5 minutes) ⚡ REQUIRED
**Status:** File created, needs hosting

**Quick Option - GitHub Gist:**
```
1. Go to https://gist.github.com (login with GitHub)
2. Open: /Users/noah/Desktop/FootyBanter/privacy-policy.html
3. Copy all contents
4. Paste into Gist
5. Filename: privacy-policy.html
6. Click "Create public gist"
7. Click "Raw" button
8. Copy URL (looks like: https://gist.githubusercontent.com/...)
9. Save this URL - you'll need it next!
```

**Alternative - Netlify Drop:**
```
1. Go to https://app.netlify.com/drop
2. Drag privacy-policy.html file
3. Get URL instantly
```

✅ Once done, you'll have: **Privacy Policy URL**

---

### 2. Wait for Build Processing (5-15 minutes)
**Status:** Check App Store Connect

```
1. Go to https://appstoreconnect.apple.com
2. My Apps → FootyBanter → TestFlight tab
3. Look for your build under "iOS Builds"
4. Wait until status shows: "Ready to Submit"
```

While waiting, do steps 3 & 4!

---

### 3. Take Screenshots (10 minutes)
**Status:** Not started

**Quick Method:**
```
1. Open Xcode
2. Select: iPhone 15 Pro Max simulator
3. Product → Run (⌘ + R)
4. Navigate to main screen (Scores tab)
5. File → New Screen Shot (⌘ + S)
6. Take at least 1 screenshot (2-3 is better)
7. Screenshots save to Desktop
```

**What to capture:**
- Priority #1: Main scores/matches screen
- Priority #2: Camera view (if you can)
- Priority #3: Any other tab

✅ Once done, you'll have: **1-3 PNG files on Desktop**

---

### 4. Complete App Store Connect Info (15 minutes)
**Status:** Ready to fill out

Go to: **App Store Connect → My Apps → FootyBanter → App Information**

**Fill out these fields:**
(Copy text from `APP_STORE_INFO.md` I created for you)

**Required Fields:**
- [ ] App Name: `FootyBanter`
- [ ] Primary Category: `Sports`
- [ ] Privacy Policy URL: **[PASTE URL FROM STEP 1]**
- [ ] Age Rating: Complete questionnaire (see APP_STORE_INFO.md)

**Upload Screenshots:**
- [ ] Go to: TestFlight → iOS → Build → App Store Connect
- [ ] Upload your screenshot(s) from Step 3

---

### 5. Set Export Compliance (2 minutes)
**Status:** Waiting for build to finish processing

```
1. TestFlight tab → Your build
2. Click "Manage" next to Export Compliance
3. Select "No" (encryption not used for export purposes)
4. Click "Start Internal Testing" (temporary)
```

---

### 6. Create External Test Group (5 minutes)
**Status:** After export compliance done

```
1. TestFlight → External Testing
2. Click "+" → Create Group
3. Group Name: "Beta Testers"
4. Add your build
5. Fill out "What to Test" (copy from APP_STORE_INFO.md)
6. Click "Submit for Review"
```

**Info to include:**
- What to Test description
- Beta App Review Information (name, email, notes)
- Test Information

---

### 7. Wait for Beta App Review (24-48 hours)
**Status:** After submission

Apple reviews your TestFlight beta. They'll check:
- App doesn't crash on launch
- Privacy policy is accessible
- App info is accurate
- No major guideline violations

You'll get email when:
- ✅ Approved (ready to add testers!)
- ❌ Rejected (usually easy fixes)

---

### 8. Add Testers & Launch! 🎉
**Status:** After approval

```
1. TestFlight → External Testing → Your Group
2. Click "+ Add Testers"
3. Enter email addresses
4. They get invite email
5. They download TestFlight app
6. They install FootyBanter
7. YOU'RE LIVE! 🚀
```

---

## 📋 Quick Reference

### Files I Created for You:
- ✅ `privacy-policy.html` - Ready to host
- ✅ `APP_STORE_INFO.md` - All text for App Store Connect
- ✅ `SCREENSHOT_GUIDE.md` - How to take screenshots
- ✅ `LAUNCH_CHECKLIST.md` - This file!

### Key Links:
- **App Store Connect:** https://appstoreconnect.apple.com
- **TestFlight Documentation:** https://developer.apple.com/testflight/
- **GitHub Gist:** https://gist.github.com
- **Netlify Drop:** https://app.netlify.com/drop

### Support Email:
- noahjguarini@gmail.com (already in privacy policy)

---

## ⏱️ Total Time Estimate

| Step | Time | Status |
|------|------|--------|
| 1. Host Privacy Policy | 5 min | 🔄 Next |
| 2. Build Processing | 5-15 min | ⏳ Auto |
| 3. Take Screenshots | 10 min | 🔄 Next |
| 4. App Store Info | 15 min | 🔄 Next |
| 5. Export Compliance | 2 min | 🔄 After #2 |
| 6. Submit for Review | 5 min | 🔄 After #5 |
| 7. Beta Review Wait | 24-48 hrs | ⏳ Apple |
| 8. Add Testers | 5 min | 🎉 Launch! |

**Active work time:** ~45 minutes
**Wait time:** 24-48 hours for Apple review

---

## 🆘 Common Issues

**Issue: "Privacy Policy URL Required"**
→ Solution: Complete Step 1 (host privacy policy)

**Issue: "Missing Screenshot"**
→ Solution: Upload at least 1 screenshot (Step 3)

**Issue: "Build Still Processing"**
→ Solution: Wait 5-15 more minutes, refresh page

**Issue: "Export Compliance Not Set"**
→ Solution: Select "No" when asked about encryption

**Issue: "Beta Review Rejected"**
→ Solution: Apple will tell you why, usually easy fix

---

## 🎯 Your Current Next Steps

RIGHT NOW, do these 3 things:

1. **📤 Host privacy policy** (5 min)
   - Use GitHub Gist method above
   - Get URL for next step

2. **📸 Take 1-2 screenshots** (10 min)
   - Use Xcode simulator
   - Just get something decent

3. **📝 Fill App Store Connect** (15 min)
   - While build is processing
   - Use APP_STORE_INFO.md as reference

Once those are done, ping me and I'll help with the submission!

---

**You've got this! 30 minutes of work, then Apple does their review, then you're live! 🚀⚽️**

