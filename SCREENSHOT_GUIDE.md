# FootyBanter - Screenshot Guide for TestFlight

## Quick Screenshot Checklist

You need **at least 1 screenshot** for External TestFlight Beta (more for full App Store release).

### Required Sizes:
- ✅ **6.7" Display** (iPhone 15 Pro Max): 1290 x 2796 pixels

---

## How to Take Screenshots (Xcode Simulator)

### Step 1: Open Simulator
```bash
1. Open Xcode
2. Select target device: iPhone 15 Pro Max
3. Product → Run (⌘ + R)
4. Wait for app to launch in simulator
```

### Step 2: Take Screenshots
```
In Simulator:
1. Navigate to the screen you want
2. Click: File → New Screen Shot (⌘ + S)
3. Screenshots save to Desktop by default
4. File name includes timestamp and device
```

### Step 3: Rename Files
```
Rename screenshots to something clear:
- 01-onboarding.png
- 02-matches.png
- 03-camera.png
- 04-feed.png
- 05-detail.png
```

---

## Recommended Screenshots (Priority Order)

### Screenshot 1: **Match Scores / Home Screen** (REQUIRED)
- Shows the main interface
- Live match scores visible
- Clean, professional look
**Best Tab:** Scores Tab or Games Tab with live matches

### Screenshot 2: **Camera View** (Recommended)
- Shows the unique dual-camera feature
- Main selling point of the app
**How:** Open camera from any match

### Screenshot 3: **Banter Feed** (Recommended)
- Shows social aspect
- Friends' banter moments
**Tab:** Banter Feed Tab (need some sample data)

### Screenshot 4: **Onboarding** (Optional)
- Team selection screen
- Shows clean UI
**How:** Log out and go through onboarding again

### Screenshot 5: **Match Detail** (Optional)
- Match statistics
- Timeline
**How:** Tap any match card

---

## Tips for Great Screenshots

✅ **DO:**
- Use iPhone 15 Pro Max simulator (matches most common device)
- Take screenshots during "good" states (data loaded, no errors)
- Show actual match data (looks more real)
- Use light mode (better contrast)
- Make sure status bar looks clean

❌ **DON'T:**
- Show loading states
- Show error messages
- Use test account names like "test@test.com"
- Show empty states (unless intentional)

---

## Quick Xcode Command

```bash
# Open Xcode project
open /Users/noah/Desktop/FootyBanter/Banter.xcodeproj

# Then:
# 1. Select iPhone 15 Pro Max as simulator
# 2. Press ⌘ + R to run
# 3. Navigate in app
# 4. Press ⌘ + S to save screenshot
```

---

## If You Need Sample Data

If your feed is empty or you need better data for screenshots, you can:

1. **Create a test account with sample content**
2. **Use TestDataGenerator** (I see you have this service!)
3. **Wait for real matches** (but that takes time)

Want me to help set up sample data for better screenshots?

---

## Upload to App Store Connect

Once you have screenshots:

1. Go to App Store Connect
2. My Apps → FootyBanter
3. App Store → (scroll to Screenshots section)
4. Click "+" to add screenshots
5. Drag and drop your images

For TestFlight Beta, you can upload minimal screenshots. For full App Store release, you'll want 3-5 high-quality ones with marketing flair.

---

## Screenshot Sizes Reference

| Device | Resolution | Display Size |
|--------|-----------|--------------|
| iPhone 15 Pro Max | 1290 x 2796 | 6.7" |
| iPhone 14 Pro Max | 1290 x 2796 | 6.7" |
| iPhone 11 Pro Max | 1242 x 2688 | 6.5" |
| iPhone 15 / 14 | 1170 x 2532 | 6.1" |

Apple automatically scales screenshots for different devices, so you mainly need the 6.7" size.

---

## Timeline

⏱️ **Time needed:** 10-15 minutes
- 5 min: Launch simulator and navigate
- 5 min: Take 3-5 screenshots
- 3 min: Rename and organize
- 2 min: Upload to App Store Connect

---

## Need Help?

If you want better screenshots with sample data or marketing polish, let me know! Otherwise, even simple screenshots of the working app are fine for TestFlight beta.

