//
//  DerbyManager.swift
//  Banter
//
//  Manages derby/rival relationships for all leagues
//  Loads data from bundled JSON
//

import Foundation

struct DerbyRelationship: Codable {
    let name: String
    let teams: [String]
}

struct DerbyManager {
    
    // MARK: - Static Data
    
    private static let derbyData: [String: [DerbyRelationship]] = {
        guard let url = Bundle.main.url(forResource: "derby_relationships", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let derbies = try? JSONDecoder().decode([String: [DerbyRelationship]].self, from: data) else {
            print("⚠️ Failed to load derby_relationships.json, using empty data")
            return [:]
        }
        return derbies
    }()
    
    // MARK: - Public Methods
    
    /// Get derby rivals for a team in a specific league
    static func getDerbyRivals(for teamName: String, in leagueName: String) -> [String] {
        guard let leagueDerbies = derbyData[leagueName] else {
            return []
        }
        
        var rivals: [String] = []
        
        for derby in leagueDerbies {
            if derby.teams.contains(teamName) {
                // Add all other teams in this derby as rivals
                rivals.append(contentsOf: derby.teams.filter { $0 != teamName })
            }
        }
        
        return Array(Set(rivals)) // Remove duplicates
    }
    
    /// Get all derby relationships for a league
    static func getAllDerbies(for leagueName: String) -> [DerbyRelationship] {
        return derbyData[leagueName] ?? []
    }
    
    /// Check if two teams are derby rivals
    static func areDerbyRivals(team1: String, team2: String, in leagueName: String) -> Bool {
        guard let leagueDerbies = derbyData[leagueName] else {
            return false
        }
        
        for derby in leagueDerbies {
            if derby.teams.contains(team1) && derby.teams.contains(team2) {
                return true
            }
        }
        
        return false
    }
    
    /// Get all leagues with derby data
    static var availableLeagues: [String] {
        return Array(derbyData.keys).sorted()
    }
}

