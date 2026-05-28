//
//  APIFootballMatch.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation

// MARK: - API-Football Response Structure

struct APIFootballResponse: Codable {
    let response: [APIFootballFixture]
}

struct APIFootballFixture: Codable, Identifiable {
    let fixture: APIFixtureInfo
    let league: APILeague
    let teams: APITeams
    let goals: APIGoals
    let score: APIScore
    let events: [APIEvent]?
    
    var id: Int { fixture.id }
}

// MARK: - Fixture Info

struct APIFixtureInfo: Codable {
    let id: Int
    let referee: String?
    let timezone: String
    let date: String
    let timestamp: Int
    let venue: APIVenue?
    let status: APIStatus
}

struct APIVenue: Codable {
    let id: Int?
    let name: String?
    let city: String?
}

struct APIStatus: Codable {
    let long: String
    let short: String
    let elapsed: Int?
}

// MARK: - Teams

struct APITeams: Codable {
    let home: APITeam
    let away: APITeam
}

struct APITeam: Codable {
    let id: Int
    let name: String
    let logo: String
}

// MARK: - Goals & Score

struct APIGoals: Codable {
    let home: Int?
    let away: Int?
}

struct APIScore: Codable {
    let halftime: APIScoreDetail
    let fulltime: APIScoreDetail
    let extratime: APIScoreDetail
    let penalty: APIScoreDetail
}

struct APIScoreDetail: Codable {
    let home: Int?
    let away: Int?
}

// MARK: - League

struct APILeague: Codable {
    let id: Int
    let name: String
    let country: String
    let logo: String?
    let flag: String?
    let season: Int
    let round: String?
}

// MARK: - Events

struct APIEvent: Codable {
    let time: APIEventTime
    let team: APIEventTeam
    let player: APIEventPlayer
    let assist: APIEventPlayer?
    let type: String
    let detail: String
    let comments: String?
}

struct APIEventTime: Codable {
    let elapsed: Int?
    let extra: Int?
}

struct APIEventTeam: Codable {
    let id: Int
    let name: String
    let logo: String
}

struct APIEventPlayer: Codable {
    let id: Int?
    let name: String?
}

// MARK: - Conversion to existing Match model

extension APIFootballFixture {
    func toMatch() -> Match {
        // Use TeamNameMapper to convert API names to short names
        let homeShortName = TeamNameMapper.toShortName(teams.home.name)
        let awayShortName = TeamNameMapper.toShortName(teams.away.name)
        
        return Match(
            id: fixture.id,
            referee: fixture.referee,
            timezone: fixture.timezone,
            date: fixture.date,
            timestamp: fixture.timestamp,
            fixture: Fixture(
                id: fixture.id,
                referee: fixture.referee,
                timezone: fixture.timezone,
                date: fixture.date,
                timestamp: fixture.timestamp,
                status: MatchStatus(
                    long: fixture.status.long,
                    short: convertStatusCode(fixture.status.short),
                    elapsed: fixture.status.elapsed
                )
            ),
            league: MatchLeague(
                id: league.id,
                name: league.name,
                country: league.country,
                logo: league.logo,
                flag: league.flag,
                season: league.season,
                round: league.round ?? "Regular Season"
            ),
            teams: Teams(
                home: TeamInfo(
                    id: teams.home.id,
                    name: homeShortName,
                    logo: teams.home.logo,
                    winner: determineWinner(isHome: true)
                ),
                away: TeamInfo(
                    id: teams.away.id,
                    name: awayShortName,
                    logo: teams.away.logo,
                    winner: determineWinner(isHome: false)
                )
            ),
            goals: Goals(
                home: goals.home,
                away: goals.away
            ),
            score: Score(
                halftime: Goals(home: score.halftime.home, away: score.halftime.away),
                fulltime: Goals(home: score.fulltime.home, away: score.fulltime.away),
                extratime: Goals(home: score.extratime.home, away: score.extratime.away),
                penalty: Goals(home: score.penalty.home, away: score.penalty.away)
            )
        )
    }
    
    /// Convert API-Football status codes to our internal codes
    private func convertStatusCode(_ apiCode: String) -> String {
        switch apiCode {
        case "TBD": return "NS"  // To Be Defined → Not Started
        case "NS": return "NS"   // Not Started
        case "1H": return "1H"   // First Half
        case "HT": return "HT"   // Halftime
        case "2H": return "2H"   // Second Half
        case "ET": return "ET"   // Extra Time
        case "P": return "P"     // Penalty
        case "FT": return "FT"   // Full Time
        case "AET": return "FT"  // After Extra Time
        case "PEN": return "FT"  // After Penalty
        case "BT": return "BT"   // Break Time
        case "SUSP": return "SUSP" // Suspended
        case "INT": return "INT" // Interrupted
        case "PST": return "PST" // Postponed
        case "CANC": return "CANC" // Cancelled
        case "ABD": return "ABD" // Abandoned
        case "AWD": return "FT"  // Technical Loss
        case "WO": return "FT"   // WalkOver
        case "LIVE": return "LIVE" // Live (generic)
        default: return apiCode
        }
    }
    
    /// Determine winner based on scores
    private func determineWinner(isHome: Bool) -> Bool? {
        guard let homeGoals = goals.home, let awayGoals = goals.away else {
            return nil
        }
        
        if homeGoals == awayGoals {
            return nil // Draw
        }
        
        if isHome {
            return homeGoals > awayGoals
        } else {
            return awayGoals > homeGoals
        }
    }
}

