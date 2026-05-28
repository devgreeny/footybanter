//
//  Team.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

struct Team: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let logo: String?
    let code: String?
    let leagueId: Int?
    let leagueName: String?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case logo
        case code
        case leagueId
        case leagueName
    }
    
    // Initializer for creating Team with league info
    init(id: Int, name: String, logo: String?, code: String?, leagueId: Int, leagueName: String) {
        self.id = id
        self.name = name
        self.logo = logo
        self.code = code
        self.leagueId = leagueId
        self.leagueName = leagueName
    }
}

// API Response wrapper
struct TeamResponse: Codable {
    let response: [TeamData]
}

struct TeamData: Codable {
    let team: Team
}

