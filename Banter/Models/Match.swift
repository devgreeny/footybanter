//
//  Match.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

struct Match: Codable, Identifiable, Hashable {
    let id: Int
    let referee: String?
    let timezone: String
    let date: String
    let timestamp: Int
    let fixture: Fixture
    let league: MatchLeague
    let teams: Teams
    let goals: Goals
    let score: Score
    
    enum CodingKeys: String, CodingKey {
        case referee
        case timezone
        case date
        case timestamp
        case fixture
        case league
        case teams
        case goals
        case score
    }
    
    // Manual initializer for creating Match instances
    init(id: Int, referee: String?, timezone: String, date: String, timestamp: Int, fixture: Fixture, league: MatchLeague, teams: Teams, goals: Goals, score: Score) {
        self.id = id
        self.referee = referee
        self.timezone = timezone
        self.date = date
        self.timestamp = timestamp
        self.fixture = fixture
        self.league = league
        self.teams = teams
        self.goals = goals
        self.score = score
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fixtureData = try container.decode(Fixture.self, forKey: .fixture)
        self.id = fixtureData.id
        self.referee = try container.decodeIfPresent(String.self, forKey: .referee)
        self.timezone = try container.decode(String.self, forKey: .timezone)
        self.date = try container.decode(String.self, forKey: .date)
        self.timestamp = try container.decode(Int.self, forKey: .timestamp)
        self.fixture = fixtureData
        self.league = try container.decode(MatchLeague.self, forKey: .league)
        self.teams = try container.decode(Teams.self, forKey: .teams)
        self.goals = try container.decode(Goals.self, forKey: .goals)
        self.score = try container.decode(Score.self, forKey: .score)
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    static func == (lhs: Match, rhs: Match) -> Bool {
        lhs.id == rhs.id
    }
}

struct Fixture: Codable, Hashable {
    let id: Int
    let referee: String?
    let timezone: String?
    let date: String?
    let timestamp: Int?
    let status: MatchStatus
    
    enum CodingKeys: String, CodingKey {
        case id
        case referee
        case timezone
        case date
        case timestamp
        case status
    }
}

struct MatchStatus: Codable, Hashable {
    let long: String
    let short: String
    let elapsed: Int?
    
    var isLive: Bool {
        ["1H", "HT", "2H", "ET", "BT", "P", "LIVE"].contains(short)
    }
    
    var isFinished: Bool {
        ["FT", "AET", "PEN"].contains(short)
    }
    
    var isPending: Bool {
        ["TBD", "NS"].contains(short)
    }
}

struct MatchLeague: Codable, Hashable {
    let id: Int
    let name: String
    let country: String
    let logo: String?
    let flag: String?
    let season: Int
    let round: String?
}

struct Teams: Codable, Hashable {
    let home: TeamInfo
    let away: TeamInfo
}

struct TeamInfo: Codable, Hashable {
    let id: Int
    let name: String
    let logo: String?
    let winner: Bool?
}

struct Goals: Codable, Hashable {
    let home: Int?
    let away: Int?
}

struct Score: Codable, Hashable {
    let halftime: Goals
    let fulltime: Goals
    let extratime: Goals
    let penalty: Goals
}

// MARK: - Match Extensions

extension Match {
    /// Match minute from API - updates when LiveMatchMonitor polls
    var estimatedMinute: Int {
        // Use API's elapsed time directly - no calculations
        return fixture.status.elapsed ?? 0
    }
    
    /// Calculate client-side elapsed time based on kickoff timestamp
    /// This helps handle API limitations where elapsed time caps at 45 or 90 during stoppage time
    private var calculatedElapsedMinute: Int {
        guard fixture.status.isLive else {
            return fixture.status.elapsed ?? 0
        }
        
        let status = fixture.status.short
        let apiElapsed = fixture.status.elapsed ?? 0
        
        // Only use calculation if API elapsed is exactly 45 or 90 (likely capped)
        // and status indicates the match is still in progress
        let isPotentiallyInStoppageTime = (status == "1H" && apiElapsed == 45) || 
                                           (status == "2H" && apiElapsed == 90)
        
        guard isPotentiallyInStoppageTime else {
            return apiElapsed
        }
        
        // Calculate time since kickoff using Match's timestamp (not Fixture's optional one)
        let kickoffTime = Date(timeIntervalSince1970: TimeInterval(self.timestamp))
        let now = Date()
        let minutesSinceKickoff = Int(now.timeIntervalSince(kickoffTime) / 60)
        
        // Estimate actual elapsed time
        // First half: minutes since kickoff
        // Second half: minutes since kickoff - 15 min halftime break
        if status == "1H" {
            return minutesSinceKickoff
        } else if status == "2H" {
            // Subtract 15-minute half-time
            return minutesSinceKickoff - 15
        }
        
        return apiElapsed
    }
    
    /// Display minute with injury time formatting (e.g., "45'+3", "90'+5")
    var displayMinute: String {
        let elapsed = calculatedElapsedMinute
        let status = fixture.status.short
        
        // First half injury time: 45' < elapsed
        if status == "1H" && elapsed > 45 {
            let injuryTime = elapsed - 45
            return "45'+\(injuryTime)"
        }
        
        // Second half injury time: 90' < elapsed (and not in extra time)
        if status == "2H" && elapsed > 90 {
            let injuryTime = elapsed - 90
            return "90'+\(injuryTime)"
        }
        
        // Extra time first half: 91-105'
        if status == "ET" && elapsed >= 91 && elapsed <= 105 {
            return "\(elapsed)'"
        }
        
        // Extra time first half injury time: 105' < elapsed
        if status == "ET" && elapsed > 105 && elapsed <= 110 {
            let injuryTime = elapsed - 105
            return "105'+\(injuryTime)"
        }
        
        // Extra time second half: 106-120'
        if status == "ET" && elapsed >= 106 && elapsed <= 120 {
            return "\(elapsed)'"
        }
        
        // Extra time second half injury time: 120' < elapsed
        if status == "ET" && elapsed > 120 {
            let injuryTime = elapsed - 120
            return "120'+\(injuryTime)"
        }
        
        // Regular display (for 1-45' and 46-90')
        return "\(elapsed)'"
    }
}

// API Response wrapper
struct MatchResponse: Codable {
    let response: [Match]
}

