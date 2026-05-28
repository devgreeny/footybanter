//
//  Friend.swift
//  Banter
//
//  Represents a friend user in the app
//

import Foundation

struct Friend: Identifiable, Codable, Hashable {
    let id: String // User ID
    let username: String
    let selectedTeamId: Int
    let selectedTeamName: String
    let createdAt: Date?
    
    init(id: String, username: String, selectedTeamId: Int, selectedTeamName: String, createdAt: Date? = nil) {
        self.id = id
        self.username = username
        self.selectedTeamId = selectedTeamId
        self.selectedTeamName = selectedTeamName
        self.createdAt = createdAt
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any], documentId: String? = nil) {
        // Use provided id field, or fall back to document ID
        guard let id = (data["id"] as? String) ?? documentId,
              let username = data["username"] as? String else {
            print("❌ Failed to parse Friend from data: \(data)")
            return nil
        }
        
        // Support both old format (selectedTeamId/selectedTeamName) and new format (mainTeam object)
        var teamId: Int?
        var teamName: String?
        
        // Try new format first (mainTeam object)
        if let mainTeam = data["mainTeam"] as? [String: Any],
           let id = mainTeam["id"] as? Int,
           let name = mainTeam["name"] as? String {
            teamId = id
            teamName = name
        }
        // Fall back to old format
        else if let oldTeamId = data["selectedTeamId"] as? Int,
                let oldTeamName = data["selectedTeamName"] as? String {
            teamId = oldTeamId
            teamName = oldTeamName
        }
        
        guard let finalTeamId = teamId, let finalTeamName = teamName else {
            print("❌ Failed to parse team data from: \(data)")
            return nil
        }
        
        self.id = id
        self.username = username
        self.selectedTeamId = finalTeamId
        self.selectedTeamName = finalTeamName
        self.createdAt = data["createdAt"] as? Date
    }
    
    /// Get the team info
    var team: PremierLeagueTeam? {
        PremierLeagueTeams.allTeams.first { $0.id == selectedTeamId }
    }
}

/// Status of a friend request
enum FriendRequestStatus: String, Codable {
    case pending
    case accepted
    case declined
}

/// Represents a friend request
struct FriendRequest: Identifiable, Codable {
    let id: String // Friendship ID
    let fromUser: Friend
    let toUserId: String
    let status: FriendRequestStatus
    let createdAt: Date?
    
    init(id: String, fromUser: Friend, toUserId: String, status: FriendRequestStatus, createdAt: Date? = nil) {
        self.id = id
        self.fromUser = fromUser
        self.toUserId = toUserId
        self.status = status
        self.createdAt = createdAt
    }
}



