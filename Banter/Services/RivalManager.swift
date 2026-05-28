//
//  RivalManager.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

class RivalManager {
    static let shared = RivalManager()
    
    private init() {}
    
    // ⚠️ Premier League teams and their rivals (using API-FOOTBALL TEAM NAMES)
    // Only main/fierce rivals based on: https://en.wikipedia.org/wiki/List_of_association_football_rivalries_in_the_United_Kingdom
    // Must match API-Football team names exactly (from TeamNameMapper.swift)
    private let premierLeagueRivals: [String: [String]] = [
        // Eternal Derbies - North London
        "Arsenal": ["Tottenham"],
        "Tottenham": ["Arsenal"],
        
        // Eternal Derbies - Northwest
        "Liverpool": ["Manchester United", "Everton"],
        "Manchester United": ["Liverpool", "Manchester City"],
        "Manchester City": ["Manchester United"],
        "Everton": ["Liverpool"],
        
        // Eternal Derbies - London
        "Chelsea": ["Arsenal", "Tottenham"],
        
        // Other Fierce Rivalries
        "Newcastle": ["Sunderland"],
        "Sunderland": ["Newcastle"],
        "Leeds": ["Manchester United"],
        "West Ham": ["Tottenham"],
        "Brighton": ["Crystal Palace"],
        "Crystal Palace": ["Brighton"],
        "Nottingham Forest": ["Derby County"],
        "Aston Villa": ["Birmingham City"],
        "Wolves": ["West Bromwich Albion"]
    ]
    
    // La Liga rivals
    private let laLigaRivals: [String: [String]] = [
        "Real Madrid": ["Barcelona", "Atletico Madrid", "Athletic Club", "Sevilla"],
        "Barcelona": ["Real Madrid", "Espanyol", "Atletico Madrid", "Valencia"],
        "Atletico Madrid": ["Real Madrid", "Barcelona", "Real Sociedad", "Sevilla"],
        "Sevilla": ["Real Betis", "Barcelona", "Real Madrid", "Atletico Madrid"],
        "Real Betis": ["Sevilla", "Barcelona", "Real Madrid"],
        "Athletic Club": ["Real Sociedad", "Real Madrid", "Barcelona"],
        "Real Sociedad": ["Athletic Club", "Barcelona", "Real Madrid"],
        "Valencia": ["Barcelona", "Real Madrid", "Levante"],
        "Espanyol": ["Barcelona", "Real Madrid"]
    ]
    
    // Serie A rivals
    private let serieARivals: [String: [String]] = [
        "AC Milan": ["Inter", "Juventus", "Napoli", "Roma"],
        "Inter": ["AC Milan", "Juventus", "Napoli", "Roma"],
        "Juventus": ["Torino", "Inter", "AC Milan", "Napoli"],
        "Roma": ["Lazio", "Napoli", "Juventus", "Inter", "AC Milan"],
        "Lazio": ["Roma", "Juventus", "Inter"],
        "Napoli": ["Juventus", "Roma", "Inter", "AC Milan"],
        "Torino": ["Juventus"]
    ]
    
    // Bundesliga rivals
    private let bundesligaRivals: [String: [String]] = [
        "Bayern Munich": ["Borussia Dortmund", "1860 Munich", "Schalke 04", "RB Leipzig"],
        "Borussia Dortmund": ["Schalke 04", "Bayern Munich", "Borussia Monchengladbach"],
        "Schalke 04": ["Borussia Dortmund", "Bayern Munich", "Bayer Leverkusen"],
        "RB Leipzig": ["Bayern Munich", "Borussia Dortmund"],
        "Borussia Monchengladbach": ["FC Koln", "Borussia Dortmund", "Bayern Munich"],
        "FC Koln": ["Borussia Monchengladbach", "Bayer Leverkusen"],
        "Bayer Leverkusen": ["FC Koln", "Schalke 04", "Bayern Munich"]
    ]
    
    // Ligue 1 rivals
    private let ligue1Rivals: [String: [String]] = [
        "Paris Saint Germain": ["Marseille", "Lyon", "Monaco", "Lille"],
        "Marseille": ["Paris Saint Germain", "Lyon", "Monaco", "Nice"],
        "Lyon": ["Saint-Etienne", "Paris Saint Germain", "Marseille"],
        "Monaco": ["Nice", "Paris Saint Germain", "Marseille"],
        "Lille": ["Lens", "Paris Saint Germain"],
        "Lens": ["Lille", "Paris Saint Germain"],
        "Saint-Etienne": ["Lyon"],
        "Nice": ["Monaco", "Marseille"]
    ]
    
    /// Get all rivals for a given team
    func getRivals(for teamName: String) -> [String] {
        // Check each league
        if let rivals = premierLeagueRivals[teamName] {
            return rivals
        }
        if let rivals = laLigaRivals[teamName] {
            return rivals
        }
        if let rivals = serieARivals[teamName] {
            return rivals
        }
        if let rivals = bundesligaRivals[teamName] {
            return rivals
        }
        if let rivals = ligue1Rivals[teamName] {
            return rivals
        }
        
        return []
    }
    
    /// Check if two teams are rivals
    func areRivals(_ team1: String, _ team2: String) -> Bool {
        let team1Rivals = getRivals(for: team1)
        let team2Rivals = getRivals(for: team2)
        
        return team1Rivals.contains(team2) || team2Rivals.contains(team1)
    }
    
    /// Filter matches to only show hatewatch games (where user's rivals are playing)
    func getHatewatchMatches(from matches: [Match], userTeam: String) -> [Match] {
        let rivals = getRivals(for: userTeam)
        
        return matches.filter { match in
            let homeTeam = match.teams.home.name
            let awayTeam = match.teams.away.name
            
            // Match involves at least one rival team
            return rivals.contains(homeTeam) || rivals.contains(awayTeam)
        }
    }
    
    /// Check if a rival team is losing in a match (for live monitoring)
    func isRivalLosing(match: Match, userTeam: String, customRivals: [String]) -> (rivalName: String, score: String)? {
        // Combine auto rivals + custom rivals
        let autoRivals = getRivals(for: userTeam)
        let allRivals = Set(autoRivals + customRivals)
        
        let homeTeam = match.teams.home.name
        let awayTeam = match.teams.away.name
        let homeScore = match.goals.home ?? 0
        let awayScore = match.goals.away ?? 0
        
        // Check if home team is a rival and losing
        if allRivals.contains(homeTeam) && homeScore < awayScore {
            return (rivalName: homeTeam, score: "\(homeScore)-\(awayScore)")
        }
        
        // Check if away team is a rival and losing
        if allRivals.contains(awayTeam) && awayScore < homeScore {
            return (rivalName: awayTeam, score: "\(awayScore)-\(homeScore)")
        }
        
        return nil
    }
    
    /// Determine if this is a "hatewatch moment" (rival is losing)
    func isHatewatchMoment(match: Match, userTeam: String) -> HatewatchMoment? {
        let rivals = getRivals(for: userTeam)
        
        guard match.fixture.status.isLive else { return nil }
        
        let homeTeam = match.teams.home.name
        let awayTeam = match.teams.away.name
        let homeScore = match.goals.home ?? 0
        let awayScore = match.goals.away ?? 0
        
        // Check if a rival team is losing
        if rivals.contains(homeTeam) && homeScore < awayScore {
            return HatewatchMoment(
                match: match,
                rivalTeam: homeTeam,
                rivalScore: homeScore,
                opponentTeam: awayTeam,
                opponentScore: awayScore,
                minute: match.fixture.status.elapsed ?? 0
            )
        }
        
        if rivals.contains(awayTeam) && awayScore < homeScore {
            return HatewatchMoment(
                match: match,
                rivalTeam: awayTeam,
                rivalScore: awayScore,
                opponentTeam: homeTeam,
                opponentScore: homeScore,
                minute: match.fixture.status.elapsed ?? 0
            )
        }
        
        return nil
    }
    
    /// Check if this is a "meteor game" (two hatewatches playing each other)
    /// When both teams in a match are rivals of the user, root for a meteor! ☄️
    func isMeteorGame(match: Match, userTeam: String, customRivals: [String]) -> Bool {
        let autoRivals = getRivals(for: userTeam)
        let allRivals = Set(autoRivals + customRivals)
        
        let homeTeam = match.teams.home.name
        let awayTeam = match.teams.away.name
        
        return allRivals.contains(homeTeam) && allRivals.contains(awayTeam)
    }
    
    /// Get all available teams (for team selection UI)
    func getAllTeams() -> [String] {
        var allTeams = Set<String>()
        
        allTeams.formUnion(premierLeagueRivals.keys)
        allTeams.formUnion(laLigaRivals.keys)
        allTeams.formUnion(serieARivals.keys)
        allTeams.formUnion(bundesligaRivals.keys)
        allTeams.formUnion(ligue1Rivals.keys)
        
        return Array(allTeams).sorted()
    }
}

// MARK: - Hatewatch Moment Model

struct HatewatchMoment: Identifiable {
    let id = UUID()
    let match: Match
    let rivalTeam: String
    let rivalScore: Int
    let opponentTeam: String
    let opponentScore: Int
    let minute: Int
    
    var notificationMessage: String {
        "🚨 Hatewatch Alert: \(opponentTeam) is beating \(rivalTeam) \(opponentScore)-\(rivalScore) in the \(minute)'"
    }
}

