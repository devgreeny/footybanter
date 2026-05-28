//
//  LeagueStandings.swift
//  Banter
//
//  League standings model for smart rival recommendations
//

import Foundation
import FirebaseFirestore

// MARK: - Standing Entry

struct StandingEntry: Codable, Hashable {
    let rank: Int
    let teamId: Int
    let teamName: String
    let points: Int
    let played: Int
    let goalDiff: Int
    
    init(rank: Int, teamId: Int, teamName: String, points: Int, played: Int, goalDiff: Int) {
        self.rank = rank
        self.teamId = teamId
        self.teamName = teamName
        self.points = points
        self.played = played
        self.goalDiff = goalDiff
    }
}

// MARK: - League Standings

struct LeagueStandings: Codable, Identifiable {
    var id: String { "league_\(leagueId)" }
    
    let leagueId: Int
    let leagueName: String
    let season: Int
    let standings: [StandingEntry]
    let titleRace: [Int] // Team IDs in title race
    let topFourRace: [Int] // Team IDs in top 4 race
    let middlePack: [Int] // Team IDs in middle of pack (safe, not competing)
    let relegationBattle: [Int] // Team IDs in relegation battle
    let lastUpdated: Date
    
    // MARK: - Initialization
    
    init(
        leagueId: Int,
        leagueName: String,
        season: Int,
        standings: [StandingEntry],
        titleRace: [Int],
        topFourRace: [Int],
        middlePack: [Int],
        relegationBattle: [Int],
        lastUpdated: Date = Date()
    ) {
        self.leagueId = leagueId
        self.leagueName = leagueName
        self.season = season
        self.standings = standings
        self.titleRace = titleRace
        self.topFourRace = topFourRace
        self.middlePack = middlePack
        self.relegationBattle = relegationBattle
        self.lastUpdated = lastUpdated
    }
    
    // MARK: - Firebase Conversion
    
    init?(from document: [String: Any]) {
        guard let leagueId = document["league_id"] as? Int,
              let leagueName = document["league_name"] as? String,
              let season = document["season"] as? Int,
              let standingsData = document["standings"] as? [[String: Any]] else {
            return nil
        }
        
        self.leagueId = leagueId
        self.leagueName = leagueName
        self.season = season
        
        // Parse standings
        self.standings = standingsData.compactMap { data in
            guard let rank = data["rank"] as? Int,
                  let teamId = data["team_id"] as? Int,
                  let teamName = data["team_name"] as? String,
                  let points = data["points"] as? Int,
                  let played = data["played"] as? Int,
                  let goalDiff = data["goal_diff"] as? Int else {
                return nil
            }
            return StandingEntry(
                rank: rank,
                teamId: teamId,
                teamName: teamName,
                points: points,
                played: played,
                goalDiff: goalDiff
            )
        }
        
        self.titleRace = document["title_race"] as? [Int] ?? []
        self.topFourRace = document["top_four_race"] as? [Int] ?? []
        self.middlePack = document["middle_pack"] as? [Int] ?? []
        self.relegationBattle = document["relegation_battle"] as? [Int] ?? []
        
        if let timestamp = document["last_updated"] as? Timestamp {
            self.lastUpdated = timestamp.dateValue()
        } else {
            self.lastUpdated = Date()
        }
    }
    
    func toFirestoreData() -> [String: Any] {
        return [
            "league_id": leagueId,
            "league_name": leagueName,
            "season": season,
            "standings": standings.map { entry in
                [
                    "rank": entry.rank,
                    "team_id": entry.teamId,
                    "team_name": entry.teamName,
                    "points": entry.points,
                    "played": entry.played,
                    "goal_diff": entry.goalDiff
                ]
            },
            "title_race": titleRace,
            "top_four_race": topFourRace,
            "middle_pack": middlePack,
            "relegation_battle": relegationBattle,
            "last_updated": Timestamp(date: lastUpdated)
        ]
    }
    
    // MARK: - Helper Methods
    
    /// Get smart rival recommendations for a given team
    ///
    /// Race classifications use MUTUALLY EXCLUSIVE statistical distribution:
    /// - Title race: points >= mean + stddev (elite) + guaranteed top 3
    /// - Top 4 race: mean <= points < mean + stddev (competitive, NOT in title)
    /// - Middle of pack: safe, not competing (NOT in any race)
    /// - Relegation: points <= mean - stddev + guaranteed bottom 3 + danger zone
    ///
    /// Danger zone: Teams within 3 points of 17th place (1 game swing = potential relegation)
    ///
    /// Priority: Title > Top 4 > Middle > Relegation (each team in exactly ONE category)
    ///
    /// These arrays are calculated by the Cloud Function weekly and stored in Firebase.
    func getSmartRivals(for teamId: Int, derbyRivals: [Int] = []) -> [Int] {
        var recommendations = derbyRivals
        
        // Determine which race the team is in (mutually exclusive)
        let inTitleRace = titleRace.contains(teamId)
        let inTopFour = topFourRace.contains(teamId)
        let _ = middlePack.contains(teamId) // Middle pack teams don't get recommendations
        let inRelegation = relegationBattle.contains(teamId)
        
        // Add teams from the same race ONLY
        if inTitleRace {
            for rivalId in titleRace where rivalId != teamId && !recommendations.contains(rivalId) {
                recommendations.append(rivalId)
            }
        } else if inTopFour {
            for rivalId in topFourRace where rivalId != teamId && !recommendations.contains(rivalId) {
                recommendations.append(rivalId)
            }
        } else if inRelegation {
            for rivalId in relegationBattle where rivalId != teamId && !recommendations.contains(rivalId) {
                recommendations.append(rivalId)
            }
        }
        // Middle pack teams get no smart recommendations (no race to fight)
        
        // Limit to 8 recommendations
        return Array(recommendations.prefix(8))
    }
    
    /// Get team name by ID
    func getTeamName(for teamId: Int) -> String? {
        return standings.first(where: { $0.teamId == teamId })?.teamName
    }
    
    /// Check if standings need update (older than 1 week)
    func needsUpdate() -> Bool {
        let oneWeekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
        return lastUpdated < oneWeekAgo
    }
}

// MARK: - Derby Management
// Derby relationships are now managed by the standalone DerbyManager struct
// which loads data from derby_relationships.json

