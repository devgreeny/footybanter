//
//  MatchEventTimeline.swift
//  Banter
//
//  Match events for timeline display (goals, cards, subs, VAR, etc.)
//

import Foundation

struct MatchEventTimelineResponse: Codable {
    let response: [MatchEventTimeline]
}

struct MatchEventTimeline: Codable, Identifiable {
    let time: MatchEventTime
    let team: MatchEventTeam
    let player: MatchEventPlayer
    let assist: MatchEventPlayer?
    let type: String
    let detail: String
    let comments: String?
    
    var id: String {
        "\(time.elapsed ?? 0)-\(type)-\(player.name ?? "unknown")"
    }
    
    var displayTime: String {
        if let elapsed = time.elapsed {
            if let extra = time.extra, extra > 0 {
                return "\(elapsed)+\(extra)'"
            }
            return "\(elapsed)'"
        }
        return "—"
    }
    
    // Helper function to extract last name from full name
    private func extractLastName(_ fullName: String) -> String {
        let components = fullName.components(separatedBy: " ")
        
        // If it's a single word (e.g., "Neymar"), return as is
        if components.count == 1 {
            return fullName
        }
        
        // Return the last component
        return components.last ?? fullName
    }
    
    var icon: String {
        switch type.lowercased() {
        case "goal":
            if detail.lowercased().contains("penalty") {
                return "P"
            } else if detail.lowercased().contains("own") {
                return "⚽" // Use soccer ball emoji instead of "OG"
            }
            return "⚽"
        case "card":
            if detail.lowercased().contains("yellow") {
                return "🟨"
            } else if detail.lowercased().contains("red") {
                return "🟥"
            }
            return "🟨"
        case "subst", "substitution":
            return "🔄"
        case "var", "var_":
            return "📺"
        default:
            return "•"
        }
    }
    
    var eventDescription: String {
        // Use last name only for cleaner display
        let fullName = player.name ?? "Unknown Player"
        let lastName = extractLastName(fullName)
        
        switch type.lowercased() {
        case "goal":
            // Clean format: just name (and assist if available)
            if let assistPlayer = assist, let assistName = assistPlayer.name, !assistName.isEmpty {
                let assistLastName = extractLastName(assistName)
                return "\(lastName) (\(assistLastName))"
            }
            return lastName
            
        case "card":
            // Just show name - emoji already indicates card type
            return lastName
            
        case "subst", "substitution":
            // Clean substitution format: "Name ON | Name OFF"
            // Note: In API-Football, player = OFF, assist = ON (counterintuitive!)
            if let assistPlayer = assist, let onPlayerName = assistPlayer.name, !onPlayerName.isEmpty {
                let onLastName = extractLastName(onPlayerName)
                return "\(onLastName) ON | \(lastName) OFF"
            }
            // If we only have one player, assume they're going off
            return "\(lastName) OFF"
            
        case "var", "var_":
            // Keep detail for VAR as it's important context
            return "\(detail)"
            
        default:
            return lastName
        }
    }
}

struct MatchEventTime: Codable {
    let elapsed: Int?
    let extra: Int?
}

struct MatchEventTeam: Codable {
    let id: Int
    let name: String
    let logo: String
}

struct MatchEventPlayer: Codable {
    let id: Int?
    let name: String?
}

