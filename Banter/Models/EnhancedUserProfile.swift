//
//  EnhancedUserProfile.swift
//  Banter
//
//  Enhanced user profile model for Phase 1 with multi-league support
//

import Foundation
import FirebaseFirestore

// MARK: - Team Selection Models

struct SelectedTeam: Codable, Hashable {
    let id: Int
    let name: String
    let emoji: String // "⭐" for main team
    
    init(id: Int, name: String, emoji: String = "⭐") {
        self.id = id
        self.name = name
        self.emoji = emoji
    }
}

struct LikedTeam: Codable, Hashable {
    let id: Int
    let name: String
    let emoji: String // "👍"
    
    init(id: Int, name: String) {
        self.id = id
        self.name = name
        self.emoji = "👍"
    }
}

struct HatedTeam: Codable, Hashable {
    let id: Int
    let name: String
    let emoji: String // "💩"
    let smartRec: Bool // Was this a smart recommendation?
    
    init(id: Int, name: String, smartRec: Bool = false) {
        self.id = id
        self.name = name
        self.emoji = "💩"
        self.smartRec = smartRec
    }
}

// MARK: - Enhanced User Profile

struct EnhancedUserProfile: Codable, Identifiable {
    let id: String // Firebase Auth UID
    var username: String // Display name
    var email: String? // User's email (for reference, auth handled by Firebase Auth)
    var profilePicUrl: String?
    
    var mainTeam: SelectedTeam
    var likedTeams: [LikedTeam]
    var hatedTeams: [HatedTeam]
    
    var mainTeamLastChanged: Date?
    var notificationSettings: NotificationSettings
    
    var fcmToken: String?
    var createdAt: Date
    var updatedAt: Date
    
    // MARK: - Initialization
    
    init(
        id: String,
        username: String,
        email: String? = nil,
        profilePicUrl: String? = nil,
        mainTeam: SelectedTeam,
        likedTeams: [LikedTeam] = [],
        hatedTeams: [HatedTeam] = [],
        mainTeamLastChanged: Date? = nil,
        notificationSettings: NotificationSettings = .default,
        fcmToken: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.username = username  // Keep original casing
        self.email = email
        self.profilePicUrl = profilePicUrl
        self.mainTeam = mainTeam
        self.likedTeams = likedTeams
        self.hatedTeams = hatedTeams
        self.mainTeamLastChanged = mainTeamLastChanged
        self.notificationSettings = notificationSettings
        self.fcmToken = fcmToken
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    // MARK: - Firebase Conversion
    
    init?(from document: [String: Any], id: String) {
        guard let username = document["username"] as? String,
              let mainTeamData = document["mainTeam"] as? [String: Any],
              let mainTeamId = mainTeamData["id"] as? Int,
              let mainTeamName = mainTeamData["name"] as? String,
              let mainTeamEmoji = mainTeamData["emoji"] as? String else {
            return nil
        }
        
        self.id = id
        self.username = username  // Keep original casing for display
        self.email = document["email"] as? String
        self.profilePicUrl = document["profilePicUrl"] as? String
        
        self.mainTeam = SelectedTeam(id: mainTeamId, name: mainTeamName, emoji: mainTeamEmoji)
        
        // Parse liked teams
        if let likedTeamsData = document["likedTeams"] as? [[String: Any]] {
            self.likedTeams = likedTeamsData.compactMap { data in
                guard let id = data["id"] as? Int,
                      let name = data["name"] as? String else {
                    return nil
                }
                return LikedTeam(id: id, name: name)
            }
        } else {
            self.likedTeams = []
        }
        
        // Parse hated teams
        if let hatedTeamsData = document["hatedTeams"] as? [[String: Any]] {
            self.hatedTeams = hatedTeamsData.compactMap { data in
                guard let id = data["id"] as? Int,
                      let name = data["name"] as? String else {
                    return nil
                }
                let smartRec = data["smartRec"] as? Bool ?? false
                return HatedTeam(id: id, name: name, smartRec: smartRec)
            }
        } else {
            self.hatedTeams = []
        }
        
        // Parse main team last changed
        if let timestamp = document["mainTeamLastChanged"] as? Timestamp {
            self.mainTeamLastChanged = timestamp.dateValue()
        } else {
            self.mainTeamLastChanged = nil
        }
        
        // Parse notification level (simple: 1=Essential, 2=Friends&Team, 3=All)
        let levelRaw = document["notificationLevel"] as? Int ?? 2
        let level = NotificationLevel(rawValue: levelRaw) ?? .extended
        self.notificationSettings = NotificationSettings(
            level: level,
            quietHoursEnabled: false,
            quietHoursStart: 22,
            quietHoursEnd: 8
        )
        
        self.fcmToken = document["fcmToken"] as? String
        
        // Parse timestamps
        if let createdTimestamp = document["createdAt"] as? Timestamp {
            self.createdAt = createdTimestamp.dateValue()
        } else {
            self.createdAt = Date()
        }
        
        if let updatedTimestamp = document["updatedAt"] as? Timestamp {
            self.updatedAt = updatedTimestamp.dateValue()
        } else {
            self.updatedAt = Date()
        }
    }
    
    func toFirestoreData() -> [String: Any] {
        var data: [String: Any] = [
            "username": username,  // Keep original casing
            "mainTeam": [
                "id": mainTeam.id,
                "name": mainTeam.name,
                "emoji": mainTeam.emoji
            ],
            "likedTeams": likedTeams.map { team in
                [
                    "id": team.id,
                    "name": team.name,
                    "emoji": team.emoji
                ]
            },
            "hatedTeams": hatedTeams.map { team in
                [
                    "id": team.id,
                    "name": team.name,
                    "emoji": team.emoji,
                    "smartRec": team.smartRec
                ]
            },
            // Notification level (1=Essential, 2=Friends&Team, 3=All)
            "notificationLevel": notificationSettings.level.rawValue,
            "updatedAt": FieldValue.serverTimestamp()
        ]
        
        if let email = email {
            data["email"] = email.lowercased()
        }
        
        if let profilePicUrl = profilePicUrl {
            data["profilePicUrl"] = profilePicUrl
        }
        
        if let mainTeamLastChanged = mainTeamLastChanged {
            data["mainTeamLastChanged"] = Timestamp(date: mainTeamLastChanged)
        }
        
        if let fcmToken = fcmToken {
            data["fcmToken"] = fcmToken
        }
        
        return data
    }
    
    // MARK: - Helper Methods
    
    /// Check if enough time has passed to change main team (30 days)
    func canChangeMainTeam() -> (canChange: Bool, nextChangeDate: Date?) {
        guard let lastChanged = mainTeamLastChanged else {
            // Never changed before, can change
            return (true, nil)
        }
        
        let thirtyDaysAgo = Calendar.current.date(byAdding: .day, value: -30, to: Date())!
        
        if lastChanged < thirtyDaysAgo {
            return (true, nil)
        } else {
            let nextChangeDate = Calendar.current.date(byAdding: .day, value: 30, to: lastChanged)
            return (false, nextChangeDate)
        }
    }
    
    /// Get all team IDs user cares about (for notification filtering)
    func getAllTeamIds() -> [Int] {
        var teamIds = [mainTeam.id]
        teamIds.append(contentsOf: likedTeams.map { $0.id })
        teamIds.append(contentsOf: hatedTeams.map { $0.id })
        return Array(Set(teamIds)) // Remove duplicates
    }
}

// MARK: - Username Document (for uniqueness check)

struct UsernameDocument: Codable {
    let uid: String
    let createdAt: Date
    
    init(uid: String, createdAt: Date = Date()) {
        self.uid = uid
        self.createdAt = createdAt
    }
    
    func toFirestoreData() -> [String: Any] {
        return [
            "uid": uid,
            "createdAt": Timestamp(date: createdAt)
        ]
    }
}

