//
//  Vote.swift
//  Banter
//
//  Model for upvote/downvote on banter moments
//

import Foundation
import FirebaseFirestore

enum VoteType: String, Codable {
    case upvote = "upvote"
    case downvote = "downvote"
}

struct Vote: Identifiable, Codable, Hashable {
    let id: String // Composite: "\(userId)_\(banterId)"
    let userId: String
    let banterId: String // UUID string of BanterMoment
    let voteType: VoteType
    let timestamp: Date
    
    init(id: String? = nil,
         userId: String,
         banterId: String,
         voteType: VoteType,
         timestamp: Date = Date()) {
        self.id = id ?? "\(userId)_\(banterId)"
        self.userId = userId
        self.banterId = banterId
        self.voteType = voteType
        self.timestamp = timestamp
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any], id: String) {
        guard let userId = data["userId"] as? String,
              let banterId = data["banterId"] as? String,
              let voteTypeString = data["voteType"] as? String,
              let voteType = VoteType(rawValue: voteTypeString) else {
            return nil
        }
        
        // Parse timestamp
        let timestamp: Date
        if let date = data["timestamp"] as? Date {
            timestamp = date
        } else if let firestoreTimestamp = data["timestamp"] as? Timestamp {
            timestamp = firestoreTimestamp.dateValue()
        } else {
            timestamp = Date()
        }
        
        self.id = id
        self.userId = userId
        self.banterId = banterId
        self.voteType = voteType
        self.timestamp = timestamp
    }
    
    /// Convert to Firestore data
    func toFirestoreData() -> [String: Any] {
        return [
            "userId": userId,
            "banterId": banterId,
            "voteType": voteType.rawValue,
            "timestamp": Timestamp(date: timestamp)
        ]
    }
}

/// Vote statistics for a banter moment
struct VoteStats: Codable, Hashable {
    var upvotes: Int
    var downvotes: Int
    
    var score: Int {
        upvotes - downvotes
    }
    
    var totalVotes: Int {
        upvotes + downvotes
    }
    
    init(upvotes: Int = 0, downvotes: Int = 0) {
        self.upvotes = upvotes
        self.downvotes = downvotes
    }
}

