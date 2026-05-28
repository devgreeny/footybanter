//
//  BanterApp.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI
import UserNotifications
import Combine
import FirebaseCore
import FirebaseFirestore
import FirebaseMessaging
import AVFoundation

@main
struct BanterApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) var scenePhase
    @StateObject private var notificationDelegate = NotificationDelegate()
    
    init() {
        // Firebase is configured in AppDelegate
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(notificationDelegate)
                .sheet(isPresented: $notificationDelegate.shouldShowCamera) {
                    if let matchEvent = notificationDelegate.matchEvent,
                       let match = notificationDelegate.match {
                        BanterCameraView(
                            matchEvent: matchEvent,
                            match: match,
                            targetFriendNames: notificationDelegate.targetFriendNames
                        )
                    } else {
                        ProgressView("Loading...")
                    }
                }
                .onAppear {
                    // Set notification delegate as early as possible
                    UNUserNotificationCenter.current().delegate = notificationDelegate
                    
                    // Pre-warm camera system for faster opens
                    Task {
                        await prewarmCamera()
                    }
                }
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            handleScenePhaseChange(newPhase)
        }
    }
    
    @MainActor
    private func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            LiveMatchMonitor.shared.startMonitoring()
            
            // Ensure notification delegate is set (redundant but safe)
            UNUserNotificationCenter.current().delegate = notificationDelegate
            
            // Check for pending FCM token (in case it wasn't saved during onboarding)
            Task {
                await savePendingFCMTokenIfNeeded()
            }
            
            // Check for pending notification launch
            Task {
                await checkPendingNotifications()
            }
            
        case .background:
            // Note: iOS allows limited background time
            // For true background monitoring, need Background App Refresh
            break
            
        case .inactive:
            break
            
        @unknown default:
            break
        }
    }
    
    @MainActor
    private func checkPendingNotifications() async {
        // Check if app was launched from a notification
        let center = UNUserNotificationCenter.current()
        let deliveredNotifications = await center.deliveredNotifications()
        
        // If there are delivered notifications and camera isn't already showing,
        // the notification handler will take care of it
        if !deliveredNotifications.isEmpty && !notificationDelegate.shouldShowCamera {
            print("📬 App has delivered notifications, waiting for user interaction")
        }
    }
    
    @MainActor
    private func savePendingFCMTokenIfNeeded() async {
        guard let userId = FirebaseManager.shared.getCurrentUserId() else {
            return
        }
        
        // Check if there's a pending FCM token first
        if let pendingToken = UserDefaults.standard.string(forKey: "pendingFCMToken") {
            print("📱 Found pending FCM token on app active, saving...")
            
            do {
                try await Firestore.firestore()
                    .collection("users")
                    .document(userId)
                    .setData(["fcmToken": pendingToken, "updatedAt": FieldValue.serverTimestamp()], merge: true)
                
                // Clear the pending token
                UserDefaults.standard.removeObject(forKey: "pendingFCMToken")
                print("✅ Pending FCM token saved on app active")
            } catch {
                print("❌ Failed to save pending FCM token: \(error.localizedDescription)")
            }
            return
        }
        
        // No pending token - fetch fresh FCM token and save it
        print("📱 No pending token, fetching fresh FCM token...")
        do {
            let token = try await Messaging.messaging().token()
            try await Firestore.firestore()
                .collection("users")
                .document(userId)
                .setData(["fcmToken": token, "updatedAt": FieldValue.serverTimestamp()], merge: true)
            print("✅ Fresh FCM token saved for user: \(userId)")
        } catch {
            print("❌ Failed to fetch/save FCM token: \(error.localizedDescription)")
        }
    }
    
    @MainActor
    private func prewarmCamera() async {
        // Pre-initialize camera system in background for faster subsequent opens
        print("🔥 Pre-warming camera system...")
        
        // Pre-request camera permission to avoid dialog on first camera open
        let cameraStatus = AVCaptureDevice.authorizationStatus(for: .video)
        if cameraStatus == .notDetermined {
            print("📸 Requesting camera permission in background...")
            // Request permission in background so it's ready when user opens camera
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted {
                print("✅ Camera permission granted")
            } else {
                print("⚠️ Camera permission denied")
            }
        } else if cameraStatus == .authorized {
            print("✅ Camera permission already granted")
        }
        
        // Check device capabilities without showing UI
        let supportsMultiCam = AVCaptureMultiCamSession.isMultiCamSupported
        
        if supportsMultiCam {
            print("✅ Device supports multi-cam - ready for fast camera opens")
        } else {
            print("ℹ️ Device uses fallback camera mode")
        }
    }
}

// MARK: - App Delegate

class AppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        // Configure Firebase
        FirebaseApp.configure()
        
        // Set FCM delegate
        Messaging.messaging().delegate = self
        
        // Request notification permissions AND register regardless of result
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error = error {
                print("❌ Notification permission error: \(error.localizedDescription)")
            }
            
            print("✅ Notification permission granted: \(granted)")
            
            // Always try to register (even if denied, we want to know if APNs works)
            DispatchQueue.main.async {
                print("🔔 Registering for remote notifications...")
                application.registerForRemoteNotifications()
            }
        }
        
        return true
    }
    
    // Manually fetch and save FCM token
    @MainActor
    private func fetchAndSaveFCMToken() async {
        do {
            let token = try await Messaging.messaging().token()
            await saveFCMToken(token)
        } catch {
            print("❌ FCM token error: \(error.localizedDescription)")
        }
    }
    
    // Called when APNs successfully registers the device
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        print("📱 APNs device token received")
        // Pass device token to FCM
        Messaging.messaging().apnsToken = deviceToken
        
        // Now fetch FCM token after APNs token is set
        Task {
            await self.fetchAndSaveFCMToken()
        }
    }
    
    // Called when APNs fails to register
    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("❌ APNs registration failed: \(error.localizedDescription)")
        print("❌ Full error: \(error)")
    }
    
    // MARK: - MessagingDelegate
    
    // Called when FCM token is refreshed
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else { return }
        
        // Save FCM token to Firestore
        Task {
            await saveFCMToken(token)
        }
    }
    
    // Save FCM token to Firestore (merge only, don't overwrite profile)
    @MainActor
    private func saveFCMToken(_ token: String) async {
        guard let userId = FirebaseManager.shared.getCurrentUserId() else {
            // Store token temporarily
            UserDefaults.standard.set(token, forKey: "pendingFCMToken")
            print("⚠️ User not authenticated yet, will save FCM token after onboarding")
            return
        }
        
        // ONLY update FCM token, don't overwrite other profile fields
        let tokenData: [String: Any] = [
            "fcmToken": token,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        
        do {
            try await Firestore.firestore()
                .collection("users")
                .document(userId)
                .setData(tokenData, merge: true)
            print("✅ FCM token saved for user: \(userId)")
        } catch {
            print("❌ FCM save error: \(error.localizedDescription)")
        }
    }
}

// MARK: - Notification Delegate

@MainActor
class NotificationDelegate: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published var shouldShowCamera = false
    @Published var matchEvent: MatchEvent?
    @Published var match: Match?
    @Published var targetFriendNames: [String]? // NEW: Friends being bantered
    
    private let db = Firestore.firestore()
    
    // Handle notification when app is in foreground
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
    
    // Handle notification tap
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print("📬 NOTIFICATION TAPPED!")
        print("UserInfo: \(userInfo)")
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        
        // Check notification type
        let notificationType = userInfo["type"] as? String ?? ""
        let shouldOpenCamera = userInfo["openCamera"] as? String == "true"
        
        print("📋 Notification type: \(notificationType), openCamera: \(shouldOpenCamera)")
        
        // Get matchId (required for most navigation)
        guard let matchIdString = userInfo["matchId"] as? String,
              let matchId = Int(matchIdString) else {
            print("❌ No matchId in notification")
            completionHandler()
            return
        }
        
        // Get additional data from notification
        let homeTeam = userInfo["homeTeam"] as? String
        let awayTeam = userInfo["awayTeam"] as? String
        let score = userInfo["score"] as? String
        let eventId = userInfo["eventId"] as? String
        let minuteString = userInfo["minute"] as? String
        let eventMinute = Int(minuteString ?? "0") ?? 0
        let momentId = userInfo["momentId"] as? String
        
        print("✅ Match: \(matchId) - \(homeTeam ?? "?") vs \(awayTeam ?? "?")")
        
        // Handle different notification types
        switch notificationType {
        case "score_update", "match_start", "match_end":
            // Navigate to the game detail view
            print("🔗 Navigating to game detail for match \(matchId)")
            DeepLinkManager.shared.navigateToGame(matchId: matchId)
            completionHandler()
            return
            
        case "gameThreadMention":
            // Navigate to the game thread
            print("🔗 Navigating to game thread for match \(matchId)")
            DeepLinkManager.shared.navigateToGameThread(matchId: matchId)
            completionHandler()
            return
            
        case "momentCommentMention":
            // Navigate to the specific moment
            if let momentId = momentId {
                print("🔗 Navigating to moment \(momentId) in match \(matchId)")
                DeepLinkManager.shared.navigateToMoment(matchId: matchId, momentId: momentId)
            } else {
                print("🔗 No momentId, navigating to game detail")
                DeepLinkManager.shared.navigateToGame(matchId: matchId)
            }
            completionHandler()
            return
            
        case "banter_prompt", "friendBanter", "friend_prematch_banter":
            // These open the camera - continue with camera logic below
            print("📸 Opening camera for banter")
            break
            
        default:
            // Unknown type - if shouldOpenCamera is true, open camera, otherwise navigate to game
            if !shouldOpenCamera {
                print("🔗 Unknown type, navigating to game detail")
                DeepLinkManager.shared.navigateToGame(matchId: matchId)
                completionHandler()
                return
            }
        }
        
        // Parse targetFriendNames if present
        var friendNames: [String]? = nil
        if let friendNamesString = userInfo["targetFriendNames"] as? String,
           let friendNamesData = friendNamesString.data(using: .utf8),
           let parsedNames = try? JSONDecoder().decode([String].self, from: friendNamesData) {
            friendNames = parsedNames
        }
        
        print("📋 Event data - eventId: \(eventId ?? "nil"), minute: \(eventMinute)")
        
        // Fetch match data and show camera
        Task { @MainActor in
            do {
                print("📥 Fetching match: \(matchId)")
                
                let matchDoc = try await db.collection("matches").document("\(matchId)").getDocument()
                guard let matchData = matchDoc.data(),
                      let match = FirebaseMatchService.shared.parseMatchFromDocument(matchData) else {
                    print("❌ Failed to fetch/parse match")
                    completionHandler()
                    return
                }
                
                print("✅ Match: \(match.teams.home.name) vs \(match.teams.away.name)")
                
                // Create a simple event for the camera (or nil for prematch)
                var event: MatchEvent? = nil
                
                // If we have an eventId, fetch the real event from Firestore
                if let matchEventId = eventId, !matchEventId.isEmpty {
                    print("📥 Fetching event: \(matchEventId)")
                    let eventDoc = try await db.collection("matchEvents").document(matchEventId).getDocument()
                    if let eventData = eventDoc.data() {
                        event = MatchEvent(from: eventData)
                        print("✅ Fetched real event: \(event?.description ?? "nil")")
                    }
                }
                
                // If no real event found but we have score data, try to find the latest goal event
                if event == nil, let scoreString = score, eventMinute > 0 {
                    print("🔍 Searching for matching goal event at minute \(eventMinute)...")
                    
                    // Query for goal events near this minute
                    let eventsSnapshot = try await db.collection("matchEvents")
                        .whereField("matchId", isEqualTo: matchId)
                        .whereField("eventType", isEqualTo: "goal")
                        .getDocuments()
                    
                    // Find the event closest to our minute
                    let candidateEvents = eventsSnapshot.documents.compactMap { doc -> MatchEvent? in
                        MatchEvent(from: doc.data())
                    }.filter { abs($0.minute - eventMinute) <= 3 }
                    
                    if let closestEvent = candidateEvents.max(by: { $0.minute < $1.minute }) {
                        event = closestEvent
                        print("✅ Found matching event: \(closestEvent.description)")
                    }
                }
                
                // If still no event, create a placeholder with the ACTUAL minute (not 0)
                if event == nil, let scoreString = score {
                    let scoreParts = scoreString.split(separator: "-")
                    if scoreParts.count == 2,
                       let homeScore = Int(scoreParts[0]),
                       let awayScore = Int(scoreParts[1]) {
                        // Use eventMinute from notification, NOT 0
                        // If minute is 0, this is truly a pre-match banter (no matchEvent needed)
                        if eventMinute > 0 {
                            // Use the original eventId if available (for proper moment grouping)
                            // Otherwise generate a consistent ID based on matchId and minute
                            let placeholderId = eventId ?? "placeholder-\(matchId)-\(eventMinute)"
                            
                            event = MatchEvent(
                                id: placeholderId,
                                matchId: matchId,
                                timestamp: Date(),
                                minute: eventMinute,  // Use actual minute from notification
                                eventType: .goal,
                                description: "Goal at \(eventMinute)' (\(homeTeam ?? "Home") \(homeScore) - \(awayScore) \(awayTeam ?? "Away"))",
                                teamId: nil,
                                teamName: nil,
                                player: nil,
                                assist: nil,
                                homeScore: homeScore,
                                awayScore: awayScore,
                                detail: nil,
                                banterCount: 0
                            )
                            print("📝 Created placeholder event at minute \(eventMinute) with id: \(placeholderId)")
                        } else {
                            // minute == 0 means pre-match, don't create event
                            print("📝 Pre-match notification - no event created")
                        }
                    }
                }
                
                // Set data and show camera
                self.match = match
                self.matchEvent = event
                self.targetFriendNames = friendNames
                
                print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                print("🎥 OPENING CAMERA - FINAL STATE:")
                print("   match: \(match.teams.home.name) vs \(match.teams.away.name)")
                print("   event ID: \(event?.id ?? "NIL")")
                print("   event minute: \(event?.minute ?? -999)")
                print("   event description: \(event?.description ?? "NIL")")
                print("   Will be pre-match: \(event == nil || event?.minute == 0)")
                print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                
                self.shouldShowCamera = true
                
                completionHandler()
            } catch {
                print("❌ Notification error: \(error.localizedDescription)")
                completionHandler()
            }
        }
    }
}
