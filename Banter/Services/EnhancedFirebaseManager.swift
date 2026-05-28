//
//  EnhancedFirebaseManager.swift
//  Banter
//
//  Enhanced Firebase manager for Phase 1 with improved data structure
//

import Foundation
import FirebaseCore
import FirebaseFirestore
import FirebaseAuth

class EnhancedFirebaseManager {
    static let shared = EnhancedFirebaseManager()
    
    private let db: Firestore
    private let auth: Auth
    
    var currentUserId: String? {
        auth.currentUser?.uid
    }
    
    private init() {
        self.db = Firestore.firestore()
        self.auth = Auth.auth()
    }
    
    // MARK: - Username Management
    
    /// Check if username is available (case-insensitive)
    func isUsernameAvailable(_ username: String) async throws -> Bool {
        let lowercaseUsername = username.lowercased()
        
        print("🔍 Checking username availability: \(lowercaseUsername)")
        
        let document = try await db.collection("usernames")
            .document(lowercaseUsername)
            .getDocument()
        
        let available = !document.exists
        print(available ? "✅ Username is available" : "❌ Username is taken")
        
        return available
    }
    
    /// Check if email is available (case-insensitive)
    func isEmailAvailable(_ email: String) async throws -> Bool {
        // Normalize email for document ID (replace . with _ to avoid Firestore path issues)
        let normalizedEmail = email.lowercased().replacingOccurrences(of: ".", with: "_")
        
        print("🔍 Checking email availability: \(email.lowercased())")
        
        let document = try await db.collection("emails")
            .document(normalizedEmail)
            .getDocument()
        
        let available = !document.exists
        print(available ? "✅ Email is available" : "❌ Email is already in use")
        
        return available
    }
    
    /// Reserve email for a user
    private func reserveEmail(_ email: String, for userId: String) async throws {
        // Normalize email for document ID
        let normalizedEmail = email.lowercased().replacingOccurrences(of: ".", with: "_")
        
        print("📝 Reserving email: \(email.lowercased())")
        
        try await db.collection("emails")
            .document(normalizedEmail)
            .setData([
                "uid": userId,
                "email": email.lowercased(),
                "createdAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Email reserved successfully")
    }
    
    /// Reserve username for a user
    private func reserveUsername(_ username: String, for userId: String) async throws {
        let lowercaseUsername = username.lowercased()
        
        print("📝 Reserving username: \(lowercaseUsername)")
        
        let usernameDoc = UsernameDocument(uid: userId)
        
        try await db.collection("usernames")
            .document(lowercaseUsername)
            .setData(usernameDoc.toFirestoreData())
        
        print("✅ Username reserved")
    }
    
    /// Release username (when user changes username)
    private func releaseUsername(_ username: String) async throws {
        let lowercaseUsername = username.lowercased()
        
        print("🗑️ Releasing username: \(lowercaseUsername)")
        
        try await db.collection("usernames")
            .document(lowercaseUsername)
            .delete()
        
        print("✅ Username released")
    }
    
    // MARK: - User Profile Management
    
    /// Create new user profile
    func createUserProfile(_ profile: EnhancedUserProfile) async throws {
        print("☁️ Creating user profile for \(profile.username)...")
        
        // Check username availability
        guard try await isUsernameAvailable(profile.username) else {
            throw FirebaseError.saveFailed("Username '\(profile.username)' is already taken")
        }
        
        // Check email availability (if provided)
        if let email = profile.email {
            guard try await isEmailAvailable(email) else {
                throw FirebaseError.saveFailed("Email '\(email)' is already in use")
            }
            // Reserve email
            try await reserveEmail(email, for: profile.id)
        }
        
        // Reserve username
        try await reserveUsername(profile.username, for: profile.id)
        
        // Create user document with createdAt timestamp
        var data = profile.toFirestoreData()
        data["createdAt"] = FieldValue.serverTimestamp()
        
        try await db.collection("users")
            .document(profile.id)
            .setData(data)
        
        print("✅ User profile created successfully")
    }
    
    /// Update user profile
    func updateUserProfile(_ profile: EnhancedUserProfile) async throws {
        print("☁️ Updating user profile for \(profile.username)...")
        
        let data = profile.toFirestoreData()
        
        try await db.collection("users")
            .document(profile.id)
            .updateData(data)
        
        print("✅ User profile updated")
    }
    
    /// Fetch user profile
    func fetchUserProfile(userId: String) async throws -> EnhancedUserProfile? {
        
        let document = try await db.collection("users")
            .document(userId)
            .getDocument()
        
        guard document.exists, let data = document.data() else {
            print("📭 No user profile found")
            return nil
        }
        
        guard let profile = EnhancedUserProfile(from: data, id: userId) else {
            print("❌ Failed to parse user profile")
            throw FirebaseError.invalidData
        }
        
        print("✅ User profile fetched")
        return profile
    }
    
    /// Update username (releases old, reserves new)
    func updateUsername(userId: String, oldUsername: String, newUsername: String) async throws {
        print("☁️ Updating username from \(oldUsername) to \(newUsername)...")
        
        // Check new username availability
        guard try await isUsernameAvailable(newUsername) else {
            throw FirebaseError.saveFailed("Username '\(newUsername)' is already taken")
        }
        
        // Release old username
        try await releaseUsername(oldUsername)
        
        // Reserve new username
        try await reserveUsername(newUsername, for: userId)
        
        // Update user document
        try await db.collection("users")
            .document(userId)
            .updateData([
                "username": newUsername,  // Keep original casing
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Username updated successfully")
    }
    
    /// Update profile picture URL
    func updateProfilePicture(userId: String, url: String) async throws {
        print("☁️ Updating profile picture...")
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "profilePicUrl": url,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Profile picture updated")
    }
    
    /// Update main team
    func updateMainTeam(userId: String, mainTeam: SelectedTeam) async throws {
        print("☁️ Updating main team to \(mainTeam.name)...")
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "mainTeam": [
                    "id": mainTeam.id,
                    "name": mainTeam.name,
                    "emoji": mainTeam.emoji
                ],
                "mainTeamLastChanged": FieldValue.serverTimestamp(),
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Main team updated")
    }
    
    /// Update liked teams
    func updateLikedTeams(userId: String, likedTeams: [LikedTeam]) async throws {
        print("☁️ Updating liked teams...")
        
        let teamsData = likedTeams.map { team in
            [
                "id": team.id,
                "name": team.name,
                "emoji": team.emoji
            ]
        }
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "likedTeams": teamsData,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Liked teams updated")
    }
    
    /// Update hated teams
    func updateHatedTeams(userId: String, hatedTeams: [HatedTeam]) async throws {
        print("☁️ Updating hated teams...")
        
        let teamsData = hatedTeams.map { team in
            [
                "id": team.id,
                "name": team.name,
                "emoji": team.emoji,
                "smartRec": team.smartRec
            ]
        }
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "hatedTeams": teamsData,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Hated teams updated")
    }
    
    /// Update notification settings (simplified to just level)
    func updateNotificationSettings(userId: String, settings: NotificationSettings) async throws {
        print("☁️ Updating notification level to \(settings.level.rawValue)...")
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "notificationLevel": settings.level.rawValue,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Notification level updated")
    }
    
    /// Update FCM token
    func updateFCMToken(userId: String, token: String) async throws {
        print("☁️ Updating FCM token...")
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "fcmToken": token,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ FCM token updated")
    }
    
    /// Update notification level (1=Essential, 2=Friends & Team, 3=All)
    func updateNotificationLevel(userId: String, level: Int) async throws {
        print("☁️ Updating notification level to \(level)...")
        
        try await db.collection("users")
            .document(userId)
            .updateData([
                "notificationLevel": level,
                "updatedAt": FieldValue.serverTimestamp()
            ])
        
        print("✅ Notification level updated")
    }
    
    // MARK: - League Standings Management
    
    /// Fetch standings for a specific league
    func fetchLeagueStandings(leagueId: Int) async throws -> LeagueStandings? {
        print("☁️ Fetching standings for league \(leagueId)...")
        
        let document = try await db.collection("standings")
            .document("league_\(leagueId)")
            .getDocument()
        
        guard document.exists, let data = document.data() else {
            print("📭 No standings found for league \(leagueId)")
            return nil
        }
        
        guard let standings = LeagueStandings(from: data) else {
            print("❌ Failed to parse standings")
            throw FirebaseError.invalidData
        }
        
        print("✅ Standings fetched")
        return standings
    }
    
    /// Save/update league standings
    func saveLeagueStandings(_ standings: LeagueStandings) async throws {
        print("☁️ Saving standings for \(standings.leagueName)...")
        
        try await db.collection("standings")
            .document("league_\(standings.leagueId)")
            .setData(standings.toFirestoreData())
        
        print("✅ Standings saved")
    }
    
    /// Fetch all league standings
    func fetchAllLeagueStandings() async throws -> [LeagueStandings] {
        print("☁️ Fetching all league standings...")
        
        let snapshot = try await db.collection("standings")
            .getDocuments()
        
        let standings = snapshot.documents.compactMap { document -> LeagueStandings? in
            let data = document.data()
            return LeagueStandings(from: data)
        }
        
        print("✅ Fetched \(standings.count) league standings")
        return standings
    }
    
    // MARK: - Search & Discovery
    
    /// Search users by username
    func searchUsersByUsername(_ query: String) async throws -> [EnhancedUserProfile] {
        print("🔍 Searching users with query: \(query)")
        
        let lowercaseQuery = query.lowercased()
        
        let snapshot = try await db.collection("users")
            .whereField("username", isGreaterThanOrEqualTo: lowercaseQuery)
            .whereField("username", isLessThan: lowercaseQuery + "\u{f8ff}")
            .limit(to: 20)
            .getDocuments()
        
        let profiles = snapshot.documents.compactMap { document -> EnhancedUserProfile? in
            let data = document.data()
            return EnhancedUserProfile(from: data, id: document.documentID)
        }
        
        print("✅ Found \(profiles.count) users")
        return profiles
    }
    
    // MARK: - Migration Support
    
    /// Check if user has completed migration to new structure
    func hasCompletedMigration(userId: String) async throws -> Bool {
        guard try await fetchUserProfile(userId: userId) != nil else {
            return false
        }
        
        // Check if profile has new structure (mainTeam exists)
        return true // If profile exists and parsed successfully, it has new structure
    }
}

