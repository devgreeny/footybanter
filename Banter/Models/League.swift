//
//  League.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

struct League: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let country: String
    let logo: String?
    let flag: String?
    let season: Int?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case country
        case logo
        case flag
        case season
    }
}

// Common league IDs from API-Football
extension League {
    static let premierLeague = 39
    static let laLiga = 140
    static let serieA = 135
    static let bundesliga = 78
    static let ligue1 = 61
    static let championsLeague = 2
}

