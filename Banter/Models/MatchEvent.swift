//
//  MatchEvent.swift
//  Banter
//
//  Created by Noah Guarini on 11/6/25.
//

import Foundation
import SwiftUI
import FirebaseFirestore

/// Represents a significant event that occurred during a match
struct MatchEvent: Identifiable, Codable, Hashable {
    let id: String                    // e.g., "1234567_goal_45" (matchId_type_minute)
    let matchId: Int
    let timestamp: Date               // When the event occurred
    let minute: Int                   // Match minute (e.g., 45)
    let eventType: BanterEventType
    let description: String           // "Goal by Bukayo Saka, Assisted by Havertz"
    
    // Team info
    let teamId: Int?                  // Which team this event is for
    let teamName: String?
    
    // Player info
    let player: String?               // Main player involved (scorer, carded player, etc.)
    let assist: String?               // Assisting player (for goals)
    
    // Score at time of event
    let homeScore: Int
    let awayScore: Int
    
    // Metadata
    let detail: String?               // Card color, sub reason, VAR decision, etc.
    let banterCount: Int              // Number of banters posted for this event
    
    init(id: String,
         matchId: Int,
         timestamp: Date,
         minute: Int,
         eventType: BanterEventType,
         description: String,
         teamId: Int? = nil,
         teamName: String? = nil,
         player: String? = nil,
         assist: String? = nil,
         homeScore: Int,
         awayScore: Int,
         detail: String? = nil,
         banterCount: Int = 0) {
        self.id = id
        self.matchId = matchId
        self.timestamp = timestamp
        self.minute = minute
        self.eventType = eventType
        self.description = description
        self.teamId = teamId
        self.teamName = teamName
        self.player = player
        self.assist = assist
        self.homeScore = homeScore
        self.awayScore = awayScore
        self.detail = detail
        self.banterCount = banterCount
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any]) {
        guard let id = data["id"] as? String,
              let matchId = data["matchId"] as? Int,
              let timestampFirebase = data["timestamp"] as? Timestamp,
              let minute = data["minute"] as? Int,
              let eventTypeString = data["eventType"] as? String,
              let eventType = BanterEventType(rawValue: eventTypeString),
              let description = data["description"] as? String,
              let homeScore = data["homeScore"] as? Int,
              let awayScore = data["awayScore"] as? Int else {
            return nil
        }
        
        self.id = id
        self.matchId = matchId
        self.timestamp = timestampFirebase.dateValue()
        self.minute = minute
        self.eventType = eventType
        self.description = description
        self.teamId = data["teamId"] as? Int
        self.teamName = data["teamName"] as? String
        self.player = data["player"] as? String
        self.assist = data["assist"] as? String
        self.homeScore = homeScore
        self.awayScore = awayScore
        self.detail = data["detail"] as? String
        self.banterCount = data["banterCount"] as? Int ?? 0
    }
    
    /// Convert to Firestore data
    func toFirestoreData() -> [String: Any] {
        var data: [String: Any] = [
            "id": id,
            "matchId": matchId,
            "timestamp": timestamp,
            "minute": minute,
            "eventType": eventType.rawValue,
            "description": description,
            "homeScore": homeScore,
            "awayScore": awayScore,
            "banterCount": banterCount
        ]
        
        if let teamId = teamId { data["teamId"] = teamId }
        if let teamName = teamName { data["teamName"] = teamName }
        if let player = player { data["player"] = player }
        if let assist = assist { data["assist"] = assist }
        if let detail = detail { data["detail"] = detail }
        
        return data
    }
    
    /// Generate a unique event ID
    static func generateEventId(matchId: Int, eventType: BanterEventType, minute: Int, index: Int = 0) -> String {
        return "\(matchId)_\(eventType.rawValue)_\(minute)_\(index)"
    }
    
    /// Color for the event type
    var eventColor: Color {
        switch eventType {
        case .goal:
            return .green
        case .card:
            return .red
        case .substitution:
            return .blue
        case .var_:
            return .purple
        case .finalWhistle:
            return .gray
        }
    }
    
    /// Icon for the event type
    var eventIcon: String {
        switch eventType {
        case .goal:
            return "⚽️"
        case .card:
            return detail == "Red Card" ? "🟥" : "🟨"
        case .substitution:
            return "🔄"
        case .var_:
            return "📺"
        case .finalWhistle:
            return "⏱️"
        }
    }
    
    /// Short title for the event
    var shortTitle: String {
        switch eventType {
        case .goal:
            return "Goal!"
        case .card:
            return detail == "Red Card" ? "Red Card!" : "Yellow Card"
        case .substitution:
            return "Substitution"
        case .var_:
            return "VAR Decision"
        case .finalWhistle:
            return "Full Time"
        }
    }
}

