//
//  PremierLeagueTeams.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

struct PremierLeagueTeam: Identifiable, Hashable {
    let id: Int // API-Football team ID
    let name: String
    let shortName: String
    
    init(id: Int, name: String, shortName: String? = nil) {
        self.id = id
        self.name = name
        self.shortName = shortName ?? name
    }
}

struct PremierLeagueTeams {
    // API-Football API
    static let competitionCode = "PL" // Premier League
    
    // ⚠️ OFFICIAL 2025 Premier League Teams from API-Football
    // IDs and names match API-Football exactly for consistency
    static let allTeams: [PremierLeagueTeam] = [
        // Alphabetically sorted by team name
        PremierLeagueTeam(id: 42, name: "Arsenal"),
        PremierLeagueTeam(id: 66, name: "Aston Villa"),
        PremierLeagueTeam(id: 35, name: "Bournemouth"),
        PremierLeagueTeam(id: 55, name: "Brentford"),
        PremierLeagueTeam(id: 51, name: "Brighton"),
        PremierLeagueTeam(id: 44, name: "Burnley"),
        PremierLeagueTeam(id: 49, name: "Chelsea"),
        PremierLeagueTeam(id: 52, name: "Crystal Palace"),
        PremierLeagueTeam(id: 45, name: "Everton"),
        PremierLeagueTeam(id: 36, name: "Fulham"),
        PremierLeagueTeam(id: 63, name: "Leeds"),
        PremierLeagueTeam(id: 40, name: "Liverpool"),
        PremierLeagueTeam(id: 50, name: "Manchester City"),
        PremierLeagueTeam(id: 33, name: "Manchester United"),
        PremierLeagueTeam(id: 34, name: "Newcastle"),
        PremierLeagueTeam(id: 65, name: "Nottingham Forest"),
        PremierLeagueTeam(id: 746, name: "Sunderland"),
        PremierLeagueTeam(id: 47, name: "Tottenham"),
        PremierLeagueTeam(id: 48, name: "West Ham"),
        PremierLeagueTeam(id: 39, name: "Wolves"),
    ]
    
    static func getTeam(byId id: Int) -> PremierLeagueTeam? {
        allTeams.first { $0.id == id }
    }
    
    static func getTeam(byName name: String) -> PremierLeagueTeam? {
        allTeams.first { $0.name.lowercased() == name.lowercased() || $0.shortName.lowercased() == name.lowercased() }
    }
}

