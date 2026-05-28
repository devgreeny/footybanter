//
//  UserMigrationService.swift
//  Banter
//
//  Service for migrating existing users to new data structure
//

import Foundation

class UserMigrationService {
    static let shared = UserMigrationService()
    
    private init() {}
    
    // MARK: - Migration Check
    
    /// Check if user needs migration to new data structure
    /// - Parameter userId: The user's Firebase UID
    /// - Returns: True if migration is needed
    func needsMigration(userId: String) async throws -> Bool {
        print("🔍 Checking if user \(userId) needs migration...")
        
        // Try to fetch enhanced profile
        let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId)
        
        if profile != nil {
            print("✅ User already has new data structure")
            return false
        }
        
        // Check if user has old structure
        let oldProfile = try await FirebaseManager.shared.fetchUserProfile(userId: userId)
        
        if oldProfile != nil {
            print("⚠️ User has old data structure - migration needed")
            return true
        }
        
        print("📭 No profile found - user is new")
        return false
    }
    
    // MARK: - Migration Process
    
    /// Migrate user from old data structure to new
    /// - Parameter userId: The user's Firebase UID
    func migrateUser(userId: String) async throws {
        print("🔄 Starting migration for user \(userId)...")
        
        // Fetch old profile data
        guard let oldData = try await FirebaseManager.shared.fetchUserProfile(userId: userId) else {
            print("❌ No old profile found")
            throw FirebaseError.invalidData
        }
        
        // Extract old data
        let oldUsername = oldData["username"] as? String ?? "user\(userId.prefix(6))"
        let oldTeamId = oldData["selectedTeamId"] as? Int ?? 0
        let oldTeamName = oldData["selectedTeamName"] as? String ?? "Unknown"
        let oldCustomRivals = oldData["customRivals"] as? [String] ?? []
        
        print("   Old data:")
        print("   - Username: \(oldUsername)")
        print("   - Team: \(oldTeamName) (ID: \(oldTeamId))")
        print("   - Custom rivals: \(oldCustomRivals.count)")
        
        // Create new profile with migrated data
        let mainTeam = SelectedTeam(id: oldTeamId, name: oldTeamName, emoji: "⭐")
        
        // Convert custom rivals to hated teams
        let hatedTeams = oldCustomRivals.compactMap { rivalName -> HatedTeam? in
            // Try to find team ID from Premier League teams
            if let plTeam = PremierLeagueTeams.allTeams.first(where: { $0.name == rivalName }) {
                return HatedTeam(id: plTeam.id, name: rivalName, smartRec: false)
            }
            return nil
        }
        
        // Create enhanced profile
        let newProfile = EnhancedUserProfile(
            id: userId,
            username: oldUsername.lowercased(),
            profilePicUrl: nil,
            mainTeam: mainTeam,
            likedTeams: [], // Empty for migrated users
            hatedTeams: hatedTeams,
            mainTeamLastChanged: Date(), // Set to now so they can change in 30 days
            notificationSettings: .default // Default notification settings
        )
        
        // Save new profile
        try await EnhancedFirebaseManager.shared.createUserProfile(newProfile)
        
        print("✅ Migration complete!")
        print("   New profile created with:")
        print("   - Main team: \(mainTeam.name)")
        print("   - Hated teams: \(hatedTeams.count)")
    }
    
    // MARK: - Migration UI
    
    /// Show migration flow to user (for them to complete missing fields)
    /// - Parameter userId: The user's Firebase UID
    /// - Returns: True if user should see migration onboarding
    func shouldShowMigrationOnboarding(userId: String) async throws -> Bool {
        // If user needs migration, show them the enhanced onboarding
        // to complete their profile with the new fields
        return try await needsMigration(userId: userId)
    }
}

