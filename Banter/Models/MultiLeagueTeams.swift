//
//  MultiLeagueTeams.swift
//  Banter
//
//  Multi-league team data manager
//  Loads team data for all 6 leagues from bundled JSON
//

import Foundation

// MARK: - Data Structures

struct LeagueTeamsData: Codable {
    let leagueId: Int
    let leagueLogo: String?
    let country: String?
    let teams: [LeagueTeamData]
    
    enum CodingKeys: String, CodingKey {
        case leagueId = "league_id"
        case leagueLogo = "league_logo"
        case country
        case teams
    }
}

struct LeagueTeamData: Codable {
    let id: Int
    let name: String
    let code: String?
    let logo: String?
    let country: String?
}

struct LeagueTeamsExport: Codable {
    let exportedAt: String
    let season: Int
    let leagues: [String: LeagueTeamsData]
    
    enum CodingKeys: String, CodingKey {
        case exportedAt = "exported_at"
        case season
        case leagues
    }
}

// MARK: - League Teams Structure

struct LeagueTeams {
    let leagueId: Int
    let leagueName: String
    let leagueLogo: String?
    let teams: [Team]
}

// MARK: - Multi-League Teams Manager

struct MultiLeagueTeams {
    
    // MARK: - Static Data
    
    static let leagues: [LeagueTeams] = {
        guard let url = Bundle.main.url(forResource: "league_teams_data", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let export = try? JSONDecoder().decode(LeagueTeamsExport.self, from: data) else {
            print("⚠️ Failed to load league_teams_data.json, using empty data")
            return []
        }
        
        // Define league order
        let leagueOrder = [
            ("Premier League", 39),
            ("La Liga", 140),
            ("Serie A", 135),
            ("Bundesliga", 78),
            ("Ligue 1", 61),
            ("Championship", 40)
        ]
        
        return leagueOrder.compactMap { (leagueName, leagueId) in
            guard let leagueData = export.leagues[leagueName] else { return nil }
            
            let teams = leagueData.teams.map { leagueTeamData in
                Team(
                    id: leagueTeamData.id,
                    name: leagueTeamData.name,
                    logo: leagueTeamData.logo,
                    code: leagueTeamData.code,
                    leagueId: leagueId,
                    leagueName: leagueName
                )
            }.sorted { $0.name < $1.name }
            
            return LeagueTeams(
                leagueId: leagueId,
                leagueName: leagueName,
                leagueLogo: leagueData.leagueLogo,
                teams: teams
            )
        }
    }()
    
    // MARK: - Helper Methods
    
    /// Get all teams across all leagues
    static func allTeams() -> [Team] {
        return leagues.flatMap { $0.teams }
    }
    
    /// Get team logo by team ID
    static func getTeamLogo(teamId: Int) -> String? {
        return allTeams().first(where: { $0.id == teamId })?.logo
    }
    
    /// Get teams for a specific league
    static func teams(forLeague leagueId: Int) -> [Team] {
        return leagues.first { $0.leagueId == leagueId }?.teams ?? []
    }
    
    /// Get teams for a specific league by name
    static func teams(forLeagueName name: String) -> [Team] {
        return leagues.first { $0.leagueName == name }?.teams ?? []
    }
    
    /// Get league name for a team
    static func leagueName(forTeamId teamId: Int) -> String? {
        for league in leagues {
            if league.teams.contains(where: { $0.id == teamId }) {
                return league.leagueName
            }
        }
        return nil
    }
    
    /// Get league ID for a team
    static func leagueId(forTeamId teamId: Int) -> Int? {
        for league in leagues {
            if league.teams.contains(where: { $0.id == teamId }) {
                return league.leagueId
            }
        }
        return nil
    }
    
    /// Get all league IDs
    static var allLeagueIds: [Int] {
        return leagues.map { $0.leagueId }
    }
    
    /// Get all league names
    static var allLeagueNames: [String] {
        return leagues.map { $0.leagueName }
    }
}

