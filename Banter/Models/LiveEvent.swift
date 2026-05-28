//
//  LiveEvent.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation

struct LiveEvent: Codable, Identifiable {
    let id = UUID()
    let time: EventTime
    let team: EventTeam
    let player: EventPlayer
    let assist: EventPlayer?
    let type: String
    let detail: String
    let comments: String?
    
    enum CodingKeys: String, CodingKey {
        case time
        case team
        case player
        case assist
        case type
        case detail
        case comments
    }
    
    var isGoal: Bool {
        type.lowercased() == "goal"
    }
    
    var isCard: Bool {
        ["yellow card", "red card"].contains(type.lowercased())
    }
}

struct EventTime: Codable, Hashable {
    let elapsed: Int
    let extra: Int?
}

struct EventTeam: Codable, Hashable {
    let id: Int
    let name: String
    let logo: String?
}

struct EventPlayer: Codable, Hashable {
    let id: Int?
    let name: String?
}

// API Response wrapper
struct EventResponse: Codable {
    let response: [LiveEvent]
}

