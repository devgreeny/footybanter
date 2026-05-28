//
//  TeamStanding.swift
//  Banter
//
//  Created by AI Assistant
//

import Foundation

struct TeamStanding: Identifiable, Codable {
    let id: String
    let rank: Int
    let teamId: Int
    let teamName: String
    let played: Int
    let won: Int
    let drawn: Int
    let lost: Int
    let goalsFor: Int
    let goalsAgainst: Int
    let goalDifference: Int
    let points: Int
    
    init(rank: Int, teamId: Int, teamName: String, played: Int, won: Int, drawn: Int, lost: Int, goalsFor: Int, goalsAgainst: Int, goalDifference: Int, points: Int) {
        self.id = "\(teamId)"
        self.rank = rank
        self.teamId = teamId
        self.teamName = teamName
        self.played = played
        self.won = won
        self.drawn = drawn
        self.lost = lost
        self.goalsFor = goalsFor
        self.goalsAgainst = goalsAgainst
        self.goalDifference = goalDifference
        self.points = points
    }
    
    init?(from data: [String: Any]) {
        guard let rank = data["rank"] as? Int,
              let teamId = data["teamId"] as? Int,
              let teamName = data["teamName"] as? String,
              let played = data["played"] as? Int,
              let won = data["won"] as? Int,
              let drawn = data["drawn"] as? Int,
              let lost = data["lost"] as? Int,
              let goalsFor = data["goalsFor"] as? Int,
              let goalsAgainst = data["goalsAgainst"] as? Int,
              let goalDifference = data["goalDifference"] as? Int,
              let points = data["points"] as? Int else {
            return nil
        }
        
        self.id = "\(teamId)"
        self.rank = rank
        self.teamId = teamId
        self.teamName = teamName
        self.played = played
        self.won = won
        self.drawn = drawn
        self.lost = lost
        self.goalsFor = goalsFor
        self.goalsAgainst = goalsAgainst
        self.goalDifference = goalDifference
        self.points = points
    }
}

