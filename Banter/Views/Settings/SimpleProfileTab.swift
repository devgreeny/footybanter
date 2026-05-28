//
//  SimpleProfileTab.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI
import UserNotifications
import FirebaseFirestore

struct SimpleProfileTab: View {
    @Binding var showOnboarding: Bool
    @State private var showAddRival = false
    @State private var newRivalName = ""
    @State private var showResetConfirm = false
    @State private var userProfile: EnhancedUserProfile?
    @State private var isLoadingProfile = true
    @State private var notificationLevel: NotificationLevel = .extended
    
    var body: some View {
        NavigationView {
            List {
                // User Profile Section
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "person.circle.fill")
                                .font(.system(size: 50))
                                .foregroundColor(.blue)
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(userProfile?.username ?? "Banter User")
                                    .font(.title3)
                                    .fontWeight(.bold)
                                
                                Text("Local Account")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                            
                            Button {
                                showOnboarding = true
                            } label: {
                                Image(systemName: "pencil")
                                    .foregroundColor(.blue)
                            }
                        }
                        
                        Divider()
                        
                        if let profile = userProfile {
                            HStack {
                                Text("⭐")
                                    .font(.title3)
                                
                                Text("Main Team:")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                Spacer()
                                
                                Text(profile.mainTeam.name)
                                    .font(.body)
                                    .fontWeight(.semibold)
                            }
                        }
                    }
                    .padding(.vertical, 8)
                }
                
                // Liked Teams Section (Other Teams You Follow)
                Section(header: Text("Other Teams You Follow")) {
                    if let profile = userProfile, !profile.likedTeams.isEmpty {
                        ForEach(profile.likedTeams, id: \.id) { team in
                            HStack {
                                Text("👍")
                                    .font(.title3)
                                
                                Text(team.name)
                                
                                Spacer()
                            }
                        }
                    } else {
                        Text("No other teams added")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .italic()
                    }
                }
                
                // Hated Teams Section (Rivals)
                Section(header: Text("Teams You Hate")) {
                    if let profile = userProfile, !profile.hatedTeams.isEmpty {
                        ForEach(profile.hatedTeams, id: \.id) { team in
                            HStack {
                                Text("💩")
                                    .font(.title3)
                                
                                Text(team.name)
                                
                                Spacer()
                            }
                        }
                    } else {
                        Text("No rival teams added")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .italic()
                    }
                }
                
                // Notification Settings
                Section(header: Text("Notifications")) {
                    ForEach(NotificationLevel.allCases) { level in
                        Button {
                            notificationLevel = level
                            saveNotificationLevel(level)
                        } label: {
                            HStack {
                                Image(systemName: level.icon)
                                    .foregroundColor(notificationLevel == level ? .blue : .gray)
                                    .frame(width: 24)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(level.title)
                                        .foregroundColor(.primary)
                                    Text(level.description)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                                
                                if notificationLevel == level {
                                    Image(systemName: "checkmark")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }
                
                // Developer Tools
                Section(header: Text("Test Features")) {
                    Button {
                        sendTestNotification()
                    } label: {
                        HStack {
                            Image(systemName: "bell.badge.fill")
                                .foregroundColor(.orange)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Test Notification")
                                    .foregroundColor(.primary)
                                Text("Arsenal 2 - 0 Tottenham")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            
                            Spacer()
                        }
                    }
                }
                
                // App Info
                Section(header: Text("About")) {
                    HStack {
                        Text("App Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Text("Storage")
                        Spacer()
                        Text("Local (UserDefaults)")
                            .foregroundColor(.secondary)
                    }
                    
                    Link(destination: URL(string: "https://www.api-football.com")!) {
                        HStack {
                            Text("Powered by API-Sports")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                    }
                }
                
                // Account Actions
                Section {
                    Button {
                        showResetConfirm = true
                    } label: {
                        HStack {
                            Image(systemName: "arrow.counterclockwise")
                            Text("Reset All Data")
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Profile")
            .alert("Add Custom Team", isPresented: $showAddRival) {
                TextField("Team Name", text: $newRivalName)
                
                Button("Cancel", role: .cancel) {
                    newRivalName = ""
                }
                
                Button("Add") {
                    addRival()
                }
                .disabled(newRivalName.trimmingCharacters(in: .whitespaces).isEmpty)
            } message: {
                Text("Enter the name of a team you want to hatewatch")
            }
            .confirmationDialog("Reset All Data", isPresented: $showResetConfirm) {
                Button("Reset Everything", role: .destructive) {
                    resetData()
                }
            } message: {
                Text("This will clear your team selection, username, favorites, and custom rivals. You'll need to go through onboarding again.")
            }
            .task {
                await loadUserProfile()
            }
            .refreshable {
                await loadUserProfile()
            }
        }
    }
    
    // MARK: - Profile Loading
    
    private func loadUserProfile() async {
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print("👤 LOADING USER PROFILE...")
        isLoadingProfile = true
        
        do {
            guard let userId = EnhancedFirebaseManager.shared.currentUserId else {
                print("❌ No current user ID")
                isLoadingProfile = false
                return
            }
            
            print("📋 User ID: \(userId)")
            
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                // Also fetch notification level from raw data
                let userDoc = try await Firestore.firestore().collection("users").document(userId).getDocument()
                let levelRaw = userDoc.data()?["notificationLevel"] as? Int ?? 2
                
                await MainActor.run {
                    self.userProfile = profile
                    self.notificationLevel = NotificationLevel(rawValue: levelRaw) ?? .extended
                    print("✅ Profile loaded successfully!")
                    print("   📛 Username: '\(profile.username)'")
                    print("   ⭐ Main Team: \(profile.mainTeam.name)")
                    print("   🔔 Notification Level: \(self.notificationLevel.title)")
                }
            } else {
                print("⚠️ No profile found for user \(userId)")
            }
        } catch {
            print("❌ Failed to load profile: \(error)")
            print("   Error details: \(error.localizedDescription)")
        }
        
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        isLoadingProfile = false
    }
    
    // MARK: - Actions
    
    private func addRival() {
        let teamName = newRivalName.trimmingCharacters(in: .whitespaces)
        guard !teamName.isEmpty else { return }
        
        UserPreferences.shared.addCustomRival(teamName)
        newRivalName = ""
    }
    
    private func resetData() {
        // Sign out from Firebase Auth
        do {
            try FirebaseManager.shared.signOut()
            print("✅ Signed out from Firebase")
        } catch {
            print("⚠️ Sign out error: \(error)")
        }
        
        // Reset local preferences
        UserPreferences.shared.reset()
        
        // The auth state listener in ContentView will automatically show LoginView
    }
    
    private func saveNotificationLevel(_ level: NotificationLevel) {
        guard let userId = EnhancedFirebaseManager.shared.currentUserId else { return }
        
        Task {
            do {
                try await EnhancedFirebaseManager.shared.updateNotificationLevel(userId: userId, level: level.rawValue)
                print("✅ Notification level saved: \(level.title)")
            } catch {
                print("❌ Failed to save notification level: \(error)")
            }
        }
    }
    
    private func sendTestNotification() {
        print("🧪 Sending test notification")
        
        // Simple notification format
        let content = UNMutableNotificationContent()
        content.title = "Arsenal 2 - 0 Tottenham"
        content.body = "Tap to see who scored"
        content.sound = .default
        content.categoryIdentifier = "BANTER_ALERT"
        
        content.userInfo = [
            "matchId": 12345,
            "type": "goal",
            "score": "2-0"
        ]
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: "test_goal_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error: \(error)")
            } else {
                print("✅ Test notification sent")
            }
        }
    }
}

#Preview {
    SimpleProfileTab(showOnboarding: .constant(false))
}

