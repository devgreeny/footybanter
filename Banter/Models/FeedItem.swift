//
//  FeedItem.swift
//  Banter
//
//  Feed item model for organizing the banter feed by game and moment
//

import Foundation

enum FeedItem: Identifiable {
    case gameHeader(match: FeedMatchInfo)
    case momentHeader(event: FeedEventInfo)
    case banterGrid(banters: [BanterMoment], eventId: String)
    
    var id: String {
        switch self {
        case .gameHeader(let match):
            return "game_\(match.matchId)"
        case .momentHeader(let event):
            return "event_\(event.matchEventId)"
        case .banterGrid(_, let eventId):
            return "grid_\(eventId)"
        }
    }
}

/// Match information for game header cards
struct FeedMatchInfo: Identifiable {
    let matchId: Int
    let homeTeam: String
    let awayTeam: String
    let homeScore: Int
    let awayScore: Int
    let status: String // "FT", "LIVE", "HT", etc.
    let leagueName: String
    let leagueId: Int
    let timestamp: Date
    
    var id: Int { matchId }
    
    var scoreString: String {
        "\(homeScore)-\(awayScore)"
    }
    
    var displayStatus: String {
        switch status.uppercased() {
        case "FT", "MATCH FINISHED":
            return "FT"
        case "1H", "FIRST HALF":
            return "1H"
        case "HT", "HALFTIME":
            return "HT"
        case "2H", "SECOND HALF":
            return "LIVE"
        case "LIVE":
            return "LIVE"
        default:
            return status
        }
    }
}

/// Event information for moment header cards
struct FeedEventInfo: Identifiable {
    let matchEventId: String
    let matchId: Int
    let minute: Int
    let eventType: BanterEventType
    let description: String
    let homeScore: Int
    let awayScore: Int
    let timestamp: Date
    
    var id: String { matchEventId }
    
    var icon: String {
        switch eventType {
        case .goal:
            return "⚽"
        case .card:
            if description.lowercased().contains("red") {
                return "🟥"
            }
            return "🟨"
        case .substitution:
            return "🔄"
        case .var_:
            return "📺"
        case .finalWhistle:
            return "⏱️"
        }
    }
    
    var scoreString: String {
        "\(homeScore)-\(awayScore)"
    }
    
    var displayTime: String {
        if eventType == .finalWhistle {
            return "FT"
        }
        return "\(minute)'"
    }
}

