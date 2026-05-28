//
//  GameBanterModels.swift
//  Banter
//
//  Local models for game-centric banter feed (client-side only)
//

import Foundation

/// Represents a game with its banter activity stats
struct GameWithBanters: Identifiable {
    let id: Int // matchId
    let match: Match
    let banters: [BanterMoment]
    
    // Computed stats
    var totalBanters: Int { banters.count }
    
    var moments: [BanterMoment.MomentType] {
        Array(Set(banters.compactMap { determineMomentType(for: $0) }))
    }
    
    var momentCount: Int { moments.count }
    
    var lastBanterTime: Date? {
        banters.map(\.timestamp).max()
    }
    
    var hasFriendBanters: Bool {
        // This would be set externally based on friend IDs
        false
    }
    
    // Score string
    var scoreString: String {
        let home = match.goals.home ?? 0
        let away = match.goals.away ?? 0
        return "\(home) - \(away)"
    }
    
    // Status display
    var statusDisplay: String {
        if match.fixture.status.isLive {
            return match.displayMinute
        } else if match.fixture.status.isFinished {
            return "FT"
        } else {
            return formatKickoffTime(match.timestamp)
        }
    }
    
    private func formatKickoffTime(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        
        // Check if the game is today
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }
        
        // Check if game is tomorrow
        if Calendar.current.isDateInTomorrow(date) {
            formatter.dateFormat = "HH:mm"
            return "Tomorrow • \(formatter.string(from: date))"
        }
        
        // Otherwise show day and date
        formatter.dateFormat = "EEE, MMM d • HH:mm"
        return formatter.string(from: date)
    }
    
    private func determineMomentType(for banter: BanterMoment) -> BanterMoment.MomentType {
        if banter.minute == 0 {
            return .preMatch
        } else if banter.minute >= 90 || banter.eventType == .finalWhistle {
            return .fullTime
        } else if let eventType = banter.eventType {
            switch eventType {
            case .goal: return .goal
            case .card: return .redCard
            default: return .matchEvent
            }
        }
        return .matchEvent
    }
}

/// Extension to group banters by moment type
extension BanterMoment {
    enum MomentType: String, CaseIterable, Hashable {
        case preMatch = "Pre-Match"
        case kickoff = "Kickoff"
        case goal = "Goal"
        case redCard = "Red Card"
        case halftime = "Halftime"
        case fullTime = "Full Time"
        case matchEvent = "Match Event"
        
        var icon: String {
            switch self {
            case .preMatch: return "flag.checkered"
            case .kickoff: return "sportscourt"
            case .goal: return "soccerball"
            case .redCard: return "rectangle.fill"
            case .halftime: return "pause.circle"
            case .fullTime: return "flag.fill"
            case .matchEvent: return "clock"
            }
        }
        
        var color: String {
            switch self {
            case .preMatch: return "blue"
            case .kickoff: return "green"
            case .goal: return "green"
            case .redCard: return "red"
            case .halftime: return "orange"
            case .fullTime: return "purple"
            case .matchEvent: return "gray"
            }
        }
    }
}

/// Represents a specific moment within a game with its banters
struct GameMoment: Identifiable {
    let id: String
    let matchId: Int
    let label: String           // e.g. "Goal – Tanaka 23'"
    let minute: Int
    let momentType: BanterMoment.MomentType
    let banters: [BanterMoment]
    let eventDescription: String?
    
    // Score at the time of this moment
    let homeScore: Int
    let awayScore: Int
    
    // Stats
    var banterCount: Int { banters.count }
    var topBanterScore: Int { banters.map(\.voteScore).max() ?? 0 }
    var topBanterAuthor: String? { 
        banters.max(by: { $0.voteScore < $1.voteScore })?.username 
    }
    
    // Preview thumbnails (up to 3)
    var previewBanters: [BanterMoment] {
        Array(banters.sorted { $0.voteScore > $1.voteScore }.prefix(3))
    }
    
    // Convenience score string
    var scoreString: String {
        "\(homeScore)-\(awayScore)"
    }
}

/// Helper to group banters into moments
struct MomentGrouper {
    
    /// Create moments from match events AND banters
    /// Match events (goals, cards, etc.) always show up even with 0 banters
    static func groupBantersIntoMoments(
        banters: [BanterMoment],
        matchEvents: [MatchEvent],
        matchId: Int,
        match: Match
    ) -> [GameMoment] {
        
        var moments: [GameMoment] = []
        
        // Step 0: Deduplicate match events (API sends placeholder then real info)
        // Group by minute + eventType, keep the one with player info
        let deduplicatedEvents = deduplicateMatchEvents(matchEvents)
        
        // Step 1: Create moments from actual match events (goals and red cards only)
        for event in deduplicatedEvents {
            // Only show goals and red cards as moments (skip yellow cards, subs, halftime, fulltime)
            guard event.eventType == .goal || 
                  (event.eventType == .card && event.detail == "Red Card") else {
                continue
            }
            
            // Find banters that match this event (same minute, same type)
            let matchingBanters = banters.filter { banter in
                // Match by minute (within 2 minute window) and event type
                let minuteMatch = abs(banter.minute - event.minute) <= 2
                let typeMatch = banter.eventType == event.eventType || banter.minute == event.minute
                return minuteMatch && typeMatch
            }.sorted { $0.voteScore > $1.voteScore }
            
            let momentType = determineMomentTypeFromEvent(event)
            let label = createLabelFromEvent(event)
            
            let moment = GameMoment(
                id: event.id,
                matchId: matchId,
                label: label,
                minute: event.minute,
                momentType: momentType,
                banters: matchingBanters,
                eventDescription: event.description,
                homeScore: event.homeScore,
                awayScore: event.awayScore
            )
            
            moments.append(moment)
        }
        
        // Step 2: Add pre-match moment (always show if match has started or is upcoming)
        let preMatchBanters = banters.filter { $0.minute == 0 }
            .sorted { $0.voteScore > $1.voteScore }
        
        let preMatchMoment = GameMoment(
            id: "\(matchId)_prematch",
            matchId: matchId,
            label: "Pre-Match",
            minute: 0,
            momentType: .preMatch,
            banters: preMatchBanters,
            eventDescription: nil,
            homeScore: 0,
            awayScore: 0
        )
        moments.insert(preMatchMoment, at: 0)
        
        // Note: Halftime and Full Time moments have been removed to focus on goals only
        
        // Sort moments by minute (pre-match first, then chronological)
        return moments.sorted { m1, m2 in
            if m1.minute == 0 && m2.minute != 0 { return true }
            if m1.minute != 0 && m2.minute == 0 { return false }
            return m1.minute < m2.minute
        }
    }
    
    /// Legacy method for backwards compatibility (no match events)
    static func groupBantersIntoMoments(
        banters: [BanterMoment],
        matchId: Int,
        match: Match
    ) -> [GameMoment] {
        return groupBantersIntoMoments(
            banters: banters,
            matchEvents: [],
            matchId: matchId,
            match: match
        )
    }
    
    private static func determineMomentTypeFromEvent(_ event: MatchEvent) -> BanterMoment.MomentType {
        switch event.eventType {
        case .goal: return .goal
        case .card: return event.detail == "Red Card" ? .redCard : .matchEvent
        default: return .matchEvent
        }
    }
    
    private static func createLabelFromEvent(_ event: MatchEvent) -> String {
        switch event.eventType {
        case .goal:
            if let player = event.player, !player.isEmpty {
                return "Goal – \(player) \(event.minute)'"
            }
            return "Goal \(event.minute)'"
        case .card:
            if event.detail == "Red Card" {
                if let player = event.player, !player.isEmpty {
                    return "Red Card – \(player) \(event.minute)'"
                }
                return "Red Card \(event.minute)'"
            }
            return "\(event.minute)'"
        default:
            return "\(event.minute)'"
        }
    }
    
    private static func cleanEventDescription(_ desc: String) -> String {
        var cleaned = desc
        if let startIndex = cleaned.firstIndex(of: "("),
           let endIndex = cleaned.lastIndex(of: ")") {
            let range = startIndex...endIndex
            cleaned.removeSubrange(range)
        }
        return cleaned.trimmingCharacters(in: .whitespaces)
    }
    
    /// Deduplicate match events - API often sends same goal at slightly different minutes
    /// Uses 3-minute bucket + team + score to group similar events
    /// Keep only one event per group, preferring ones with player names
    private static func deduplicateMatchEvents(_ events: [MatchEvent]) -> [MatchEvent] {
        // Group by 3-minute bucket + eventType + team + score
        // This handles API sending same goal at 14' and 15'
        let grouped = Dictionary(grouping: events) { event -> String in
            let minuteBucket = (event.minute / 3) * 3  // 0-2 -> 0, 3-5 -> 3, etc.
            let teamId = event.teamId ?? 0
            let score = "\(event.homeScore)-\(event.awayScore)"
            return "\(minuteBucket)_\(event.eventType.rawValue)_\(teamId)_\(score)"
        }
        
        // For each group, keep the best one (has real player name, not "Player" or nil)
        return grouped.values.compactMap { group -> MatchEvent? in
            // Sort: prefer events with valid player names, then by minute (prefer more accurate)
            let sorted = group.sorted { e1, e2 in
                let p1Valid = isValidPlayerName(e1.player)
                let p2Valid = isValidPlayerName(e2.player)
                
                if p1Valid && !p2Valid { return true }
                if !p1Valid && p2Valid { return false }
                
                // Both valid or both invalid - prefer later minute (more accurate), then newer timestamp
                if e1.minute != e2.minute {
                    return e1.minute > e2.minute
                }
                return e1.timestamp > e2.timestamp
            }
            return sorted.first
        }
    }
    
    private static func isValidPlayerName(_ name: String?) -> Bool {
        guard let name = name else { return false }
        let invalidNames = ["Player", "Unknown", "N/A", ""]
        return !invalidNames.contains(name)
    }
}

