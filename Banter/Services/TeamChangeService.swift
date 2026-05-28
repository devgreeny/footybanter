//
//  TeamChangeService.swift
//  Banter
//
//  Service for managing team changes with 30-day cooldown logic
//

import Foundation

enum TeamChangeError: Error {
    case cooldownActive(nextChangeDate: Date)
    case notAuthenticated
    case updateFailed(String)
    
    var localizedDescription: String {
        switch self {
        case .cooldownActive(let nextChangeDate):
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            return "You can change your main team on \(formatter.string(from: nextChangeDate))"
        case .notAuthenticated:
            return "User is not authenticated"
        case .updateFailed(let message):
            return "Failed to update team: \(message)"
        }
    }
}

class TeamChangeService {
    static let shared = TeamChangeService()
    
    private let cooldownDays = 30
    
    private init() {}
    
    // MARK: - Main Team Changes
    
    /// Check if user can change their main team
    /// - Parameter userId: The user's Firebase UID
    /// - Returns: Tuple with canChange boolean and next change date if applicable
    func canChangeMainTeam(userId: String) async throws -> (canChange: Bool, nextChangeDate: Date?) {
        print("🔍 Checking main team change eligibility for user \(userId)...")
        
        guard let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) else {
            print("❌ No user profile found")
            throw TeamChangeError.notAuthenticated
        }
        
        let result = profile.canChangeMainTeam()
        
        if result.canChange {
            print("✅ User can change main team")
        } else if let nextDate = result.nextChangeDate {
            print("⏳ User must wait until \(nextDate)")
        }
        
        return result
    }
    
    /// Change user's main team (with cooldown check)
    /// - Parameters:
    ///   - userId: The user's Firebase UID
    ///   - newTeam: The new main team
    func changeMainTeam(userId: String, newTeam: SelectedTeam) async throws {
        print("🔄 Attempting to change main team for user \(userId) to \(newTeam.name)...")
        
        // Check cooldown
        let (canChange, nextChangeDate) = try await canChangeMainTeam(userId: userId)
        
        guard canChange else {
            print("❌ Cooldown active")
            throw TeamChangeError.cooldownActive(nextChangeDate: nextChangeDate ?? Date())
        }
        
        // Update main team
        do {
            try await EnhancedFirebaseManager.shared.updateMainTeam(
                userId: userId,
                mainTeam: newTeam
            )
            print("✅ Main team changed to \(newTeam.name)")
        } catch {
            print("❌ Failed to change main team: \(error.localizedDescription)")
            throw TeamChangeError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Liked Teams (No Cooldown)
    
    /// Update liked teams (no cooldown restrictions)
    /// - Parameters:
    ///   - userId: The user's Firebase UID
    ///   - likedTeams: Array of liked teams
    func updateLikedTeams(userId: String, likedTeams: [LikedTeam]) async throws {
        print("🔄 Updating liked teams for user \(userId)...")
        
        do {
            try await EnhancedFirebaseManager.shared.updateLikedTeams(
                userId: userId,
                likedTeams: likedTeams
            )
            print("✅ Liked teams updated (\(likedTeams.count) teams)")
        } catch {
            print("❌ Failed to update liked teams: \(error.localizedDescription)")
            throw TeamChangeError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Hated Teams (No Cooldown)
    
    /// Update hated teams (no cooldown restrictions)
    /// - Parameters:
    ///   - userId: The user's Firebase UID
    ///   - hatedTeams: Array of hated teams
    func updateHatedTeams(userId: String, hatedTeams: [HatedTeam]) async throws {
        print("🔄 Updating hated teams for user \(userId)...")
        
        do {
            try await EnhancedFirebaseManager.shared.updateHatedTeams(
                userId: userId,
                hatedTeams: hatedTeams
            )
            print("✅ Hated teams updated (\(hatedTeams.count) teams)")
        } catch {
            print("❌ Failed to update hated teams: \(error.localizedDescription)")
            throw TeamChangeError.updateFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Helper Methods
    
    /// Get time remaining until next allowed main team change
    /// - Parameter userId: The user's Firebase UID
    /// - Returns: TimeInterval in seconds, or nil if can change now
    func getTimeUntilNextChange(userId: String) async throws -> TimeInterval? {
        let (canChange, nextChangeDate) = try await canChangeMainTeam(userId: userId)
        
        if canChange {
            return nil
        } else if let nextDate = nextChangeDate {
            return nextDate.timeIntervalSinceNow
        }
        
        return nil
    }
    
    /// Get formatted string for time remaining
    /// - Parameter userId: The user's Firebase UID
    /// - Returns: Formatted string like "23 days remaining" or "Can change now"
    func getFormattedTimeRemaining(userId: String) async throws -> String {
        guard let timeRemaining = try await getTimeUntilNextChange(userId: userId) else {
            return "Can change now"
        }
        
        let days = Int(timeRemaining / 86400) // seconds in a day
        
        if days > 0 {
            return "\(days) day\(days == 1 ? "" : "s") remaining"
        } else {
            let hours = Int(timeRemaining / 3600)
            return "\(hours) hour\(hours == 1 ? "" : "s") remaining"
        }
    }
}

