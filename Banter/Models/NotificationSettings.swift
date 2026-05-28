//
//  NotificationSettings.swift
//  Banter
//
//  Simplified notification preferences
//

import Foundation

// MARK: - Notification Level

enum NotificationLevel: Int, Codable, CaseIterable, Identifiable {
    case essential = 1      // Your team + friends' teams + @mentions
    case extended = 2       // Essential + hated teams + liked teams
    
    var id: Int { rawValue }
    
    var title: String {
        switch self {
        case .essential: return "Essential"
        case .extended: return "Extended"
        }
    }
    
    var description: String {
        switch self {
        case .essential:
            return "Your team, friends' teams, @mentions"
        case .extended:
            return "Essential + rivals and liked teams"
        }
    }
    
    var detailedDescription: String {
        switch self {
        case .essential:
            return """
            • Score updates for your team
            • Banter prompts when your team scores
            • Banter prompts when friends' teams concede
            • @mentions and tags
            • Match start/end for your team
            """
        case .extended:
            return """
            • Everything in Essential
            • Score updates for rivals (hated teams)
            • Banter prompts when rivals concede
            • Score updates for liked teams
            • Match start/end for rivals & liked teams
            """
        }
    }
    
    var icon: String {
        switch self {
        case .essential: return "bell.badge"
        case .extended: return "bell.fill"
        }
    }
}

// MARK: - Notification Settings

struct NotificationSettings: Codable, Equatable {
    var level: NotificationLevel
    var quietHoursEnabled: Bool
    var quietHoursStart: Int // Hour (0-23), e.g., 22 for 10pm
    var quietHoursEnd: Int   // Hour (0-23), e.g., 8 for 8am
    
    static var `default`: NotificationSettings {
        NotificationSettings(
            level: .extended,
            quietHoursEnabled: false,
            quietHoursStart: 22,
            quietHoursEnd: 8
        )
    }
    
    /// Convert to Firestore data
    func toFirestoreData() -> [String: Any] {
        return [
            "notificationLevel": level.rawValue,
            "quietHoursEnabled": quietHoursEnabled,
            "quietHoursStart": quietHoursStart,
            "quietHoursEnd": quietHoursEnd
        ]
    }
    
    /// Initialize from Firestore data
    init(from data: [String: Any]) {
        let levelRaw = data["notificationLevel"] as? Int ?? 2
        self.level = NotificationLevel(rawValue: levelRaw) ?? .extended
        self.quietHoursEnabled = data["quietHoursEnabled"] as? Bool ?? false
        self.quietHoursStart = data["quietHoursStart"] as? Int ?? 22
        self.quietHoursEnd = data["quietHoursEnd"] as? Int ?? 8
    }
    
    init(level: NotificationLevel, quietHoursEnabled: Bool, quietHoursStart: Int, quietHoursEnd: Int) {
        self.level = level
        self.quietHoursEnabled = quietHoursEnabled
        self.quietHoursStart = quietHoursStart
        self.quietHoursEnd = quietHoursEnd
    }
}

// MARK: - Legacy Support (for existing code that references old types)

enum NotificationScope: String, Codable, CaseIterable, Identifiable {
    case allGames = "all_games"
    case teamsAndRivals = "teams_rivals"
    case mainTeamOnly = "main_team"
    case noScores = "no_scores"
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .allGames: return "All Games"
        case .teamsAndRivals: return "My Teams & Rivals"
        case .mainTeamOnly: return "My Main Team Only"
        case .noScores: return "No Score Updates"
        }
    }
    
    var description: String { title }
    var icon: String { "bell" }
}

struct NotificationEventTypes: Codable, Equatable {
    var goals: Bool = true
    var var_: Bool = false
    var cards: Bool = false
    var subs: Bool = false
    var kickoff: Bool = false
    var halfTime: Bool = false
    var fullTime: Bool = false
    
    static var all: NotificationEventTypes { NotificationEventTypes() }
    static var none: NotificationEventTypes { NotificationEventTypes(goals: false) }
    static var goalsOnly: NotificationEventTypes { NotificationEventTypes() }
    
    enum CodingKeys: String, CodingKey {
        case goals, var_ = "var", cards, subs, kickoff, halfTime, fullTime
    }
}
