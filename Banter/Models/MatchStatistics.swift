//
//  MatchStatistics.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation

// MARK: - Match Statistics Response

struct MatchStatisticsResponse: Codable {
    let response: [TeamStatistics]
}

struct TeamStatistics: Codable {
    let team: StatTeam
    let statistics: [Statistic]
}

struct StatTeam: Codable {
    let id: Int
    let name: String
    let logo: String
}

struct Statistic: Codable {
    let type: String
    let value: StatValue
}

// API-Football returns stats as either String or Int
enum StatValue: Codable {
    case string(String)
    case int(Int)
    case null
    
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        
        if let intValue = try? container.decode(Int.self) {
            self = .int(intValue)
        } else if let stringValue = try? container.decode(String.self) {
            self = .string(stringValue)
        } else if container.decodeNil() {
            self = .null
        } else {
            throw DecodingError.typeMismatch(
                StatValue.self,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Expected String, Int, or null"
                )
            )
        }
    }
    
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value):
            try container.encode(value)
        case .int(let value):
            try container.encode(value)
        case .null:
            try container.encodeNil()
        }
    }
    
    var displayValue: String {
        switch self {
        case .string(let value):
            return value
        case .int(let value):
            return "\(value)"
        case .null:
            return "N/A"
        }
    }
}

// MARK: - Formatted Statistics

struct FormattedMatchStatistics {
    let homeTeam: String
    let awayTeam: String
    let homeStats: [String: String]
    let awayStats: [String: String]
    
    /// Key statistics to display
    static let keyStats = [
        "Shots on Goal",
        "Shots off Goal",
        "Total Shots",
        "Blocked Shots",
        "Shots insidebox",
        "Shots outsidebox",
        "Fouls",
        "Corner Kicks",
        "Offsides",
        "Ball Possession",
        "Yellow Cards",
        "Red Cards",
        "Goalkeeper Saves",
        "Total passes",
        "Passes accurate",
        "Passes %",
    ]
    
    init(response: MatchStatisticsResponse) {
        guard response.response.count >= 2 else {
            self.homeTeam = ""
            self.awayTeam = ""
            self.homeStats = [:]
            self.awayStats = [:]
            return
        }
        
        let team1 = response.response[0]
        let team2 = response.response[1]
        
        self.homeTeam = team1.team.name
        self.awayTeam = team2.team.name
        
        var home: [String: String] = [:]
        var away: [String: String] = [:]
        
        for stat in team1.statistics {
            home[stat.type] = stat.value.displayValue
        }
        
        for stat in team2.statistics {
            away[stat.type] = stat.value.displayValue
        }
        
        self.homeStats = home
        self.awayStats = away
    }
    
    // Direct initializer for Firebase data
    init(homeTeam: String, awayTeam: String, homeStats: [String: String], awayStats: [String: String]) {
        self.homeTeam = homeTeam
        self.awayTeam = awayTeam
        self.homeStats = homeStats
        self.awayStats = awayStats
    }
    
    func getStat(_ key: String, isHome: Bool) -> String {
        let stats = isHome ? homeStats : awayStats
        return stats[key] ?? "N/A"
    }
}

