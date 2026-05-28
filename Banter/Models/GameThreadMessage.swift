//
//  GameThreadMessage.swift
//  Banter
//
//  Model for game thread messages with @mention support
//

import Foundation
import FirebaseFirestore

struct GameThreadMessage: Identifiable, Codable, Hashable {
    let id: String
    let matchId: Int
    let userId: String
    let username: String
    let content: String
    let timestamp: Date
    
    // @mention support
    let mentionedUserIds: [String]  // User IDs that were @mentioned
    let mentionedUsernames: [String]  // Usernames for display
    
    // User's team (for visual distinction)
    let userTeamId: Int?
    let userTeamName: String?
    
    // Metadata
    let isEdited: Bool
    let editedAt: Date?
    
    init(
        id: String = UUID().uuidString,
        matchId: Int,
        userId: String,
        username: String,
        content: String,
        timestamp: Date = Date(),
        mentionedUserIds: [String] = [],
        mentionedUsernames: [String] = [],
        userTeamId: Int? = nil,
        userTeamName: String? = nil,
        isEdited: Bool = false,
        editedAt: Date? = nil
    ) {
        self.id = id
        self.matchId = matchId
        self.userId = userId
        self.username = username
        self.content = content
        self.timestamp = timestamp
        self.mentionedUserIds = mentionedUserIds
        self.mentionedUsernames = mentionedUsernames
        self.userTeamId = userTeamId
        self.userTeamName = userTeamName
        self.isEdited = isEdited
        self.editedAt = editedAt
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any], id: String) {
        guard let matchId = data["matchId"] as? Int,
              let userId = data["userId"] as? String,
              let username = data["username"] as? String,
              let content = data["content"] as? String else {
            return nil
        }
        
        // Parse timestamp
        let timestamp: Date
        if let date = data["timestamp"] as? Date {
            timestamp = date
        } else if let firestoreTimestamp = data["timestamp"] as? Timestamp {
            timestamp = firestoreTimestamp.dateValue()
        } else {
            timestamp = Date()
        }
        
        // Parse editedAt
        var editedAt: Date? = nil
        if let date = data["editedAt"] as? Date {
            editedAt = date
        } else if let firestoreTimestamp = data["editedAt"] as? Timestamp {
            editedAt = firestoreTimestamp.dateValue()
        }
        
        self.id = id
        self.matchId = matchId
        self.userId = userId
        self.username = username
        self.content = content
        self.timestamp = timestamp
        self.mentionedUserIds = data["mentionedUserIds"] as? [String] ?? []
        self.mentionedUsernames = data["mentionedUsernames"] as? [String] ?? []
        self.userTeamId = data["userTeamId"] as? Int
        self.userTeamName = data["userTeamName"] as? String
        self.isEdited = data["isEdited"] as? Bool ?? false
        self.editedAt = editedAt
    }
    
    /// Convert to Firestore data
    func toFirestoreData() -> [String: Any] {
        var data: [String: Any] = [
            "matchId": matchId,
            "userId": userId,
            "username": username,
            "content": content,
            "timestamp": Timestamp(date: timestamp),
            "mentionedUserIds": mentionedUserIds,
            "mentionedUsernames": mentionedUsernames,
            "isEdited": isEdited
        ]
        
        if let userTeamId = userTeamId {
            data["userTeamId"] = userTeamId
        }
        
        if let userTeamName = userTeamName {
            data["userTeamName"] = userTeamName
        }
        
        if let editedAt = editedAt {
            data["editedAt"] = Timestamp(date: editedAt)
        }
        
        return data
    }
    
    /// Relative time string
    var relativeTimeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    /// Check if current user was mentioned
    func mentionsUser(_ userId: String) -> Bool {
        mentionedUserIds.contains(userId)
    }
    
    /// Parse @mentions from content string and return (cleanContent, mentionedUsernames)
    static func parseMentions(from content: String) -> [String] {
        let pattern = "@(\\w+)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return []
        }
        
        let range = NSRange(content.startIndex..., in: content)
        let matches = regex.matches(in: content, options: [], range: range)
        
        return matches.compactMap { match -> String? in
            guard let usernameRange = Range(match.range(at: 1), in: content) else {
                return nil
            }
            return String(content[usernameRange])
        }
    }
}

// MARK: - Game Thread Info

struct GameThreadInfo: Identifiable {
    let id: Int  // matchId
    let match: Match
    let messageCount: Int
    let lastMessageTime: Date?
    let participantCount: Int
    let isActive: Bool  // Open anytime before game, closes 5h after
    
    /// Check if thread is currently active based on match time
    /// Thread is open anytime before the match and closes 5 hours after
    static func isThreadActive(matchTimestamp: Int, matchStatus: String) -> Bool {
        let matchDate = Date(timeIntervalSince1970: TimeInterval(matchTimestamp))
        let now = Date()
        
        // 5 hours after match (assuming 2h match + 5h buffer = 7h after kickoff)
        let windowEnd = matchDate.addingTimeInterval(7 * 60 * 60)
        
        // Thread is active anytime before match and up to 5h after it ends
        return now <= windowEnd
    }
}

