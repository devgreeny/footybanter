//
//  Friendship.swift
//  Banter
//
//  Represents the relationship between two users
//

import Foundation

struct Friendship: Identifiable, Codable, Hashable {
    let id: String // Friendship ID (sorted combination of user IDs)
    let userId1: String
    let userId2: String
    var status: FriendRequestStatus
    let requestedBy: String
    let createdAt: Date?
    var acceptedAt: Date?
    
    init(id: String, userId1: String, userId2: String, status: FriendRequestStatus, requestedBy: String, createdAt: Date? = nil, acceptedAt: Date? = nil) {
        self.id = id
        self.userId1 = userId1
        self.userId2 = userId2
        self.status = status
        self.requestedBy = requestedBy
        self.createdAt = createdAt
        self.acceptedAt = acceptedAt
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any]) {
        guard let id = data["id"] as? String,
              let userId1 = data["userId1"] as? String,
              let userId2 = data["userId2"] as? String,
              let statusString = data["status"] as? String,
              let status = FriendRequestStatus(rawValue: statusString),
              let requestedBy = data["requestedBy"] as? String else {
            return nil
        }
        
        self.id = id
        self.userId1 = userId1
        self.userId2 = userId2
        self.status = status
        self.requestedBy = requestedBy
        self.createdAt = data["createdAt"] as? Date
        self.acceptedAt = data["acceptedAt"] as? Date
    }
    
    /// Get the other user's ID in the friendship
    func getOtherUserId(currentUserId: String) -> String? {
        if userId1 == currentUserId {
            return userId2
        } else if userId2 == currentUserId {
            return userId1
        }
        return nil
    }
    
    /// Check if friendship is accepted
    var isAccepted: Bool {
        return status == .accepted
    }
    
    /// Check if current user sent the request
    func didUserSendRequest(userId: String) -> Bool {
        return requestedBy == userId
    }
}




