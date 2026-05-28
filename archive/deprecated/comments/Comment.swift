//
//  Comment.swift
//  Banter
//
//  Model for comments on banter moments with threading support
//

import Foundation
import FirebaseFirestore

struct Comment: Identifiable, Codable, Hashable {
    let id: String // Document ID
    let banterId: String // UUID string of BanterMoment
    let userId: String
    let username: String
    let content: String
    let timestamp: Date
    
    // Threading support
    let parentCommentId: String? // nil for top-level comments
    let replyCount: Int
    
    // Metadata
    let isEdited: Bool
    let editedAt: Date?
    
    init(id: String = UUID().uuidString,
         banterId: String,
         userId: String,
         username: String,
         content: String,
         timestamp: Date = Date(),
         parentCommentId: String? = nil,
         replyCount: Int = 0,
         isEdited: Bool = false,
         editedAt: Date? = nil) {
        self.id = id
        self.banterId = banterId
        self.userId = userId
        self.username = username
        self.content = content
        self.timestamp = timestamp
        self.parentCommentId = parentCommentId
        self.replyCount = replyCount
        self.isEdited = isEdited
        self.editedAt = editedAt
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any], id: String) {
        guard let banterId = data["banterId"] as? String,
              let userId = data["userId"] as? String,
              let username = data["username"] as? String,
              let content = data["content"] as? String else {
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
        
        // Parse editedAt
        var editedAt: Date? = nil
        if let date = data["editedAt"] as? Date {
            editedAt = date
        } else if let firestoreTimestamp = data["editedAt"] as? Timestamp {
            editedAt = firestoreTimestamp.dateValue()
        }
        
        self.id = id
        self.banterId = banterId
        self.userId = userId
        self.username = username
        self.content = content
        self.timestamp = timestamp
        self.parentCommentId = data["parentCommentId"] as? String
        self.replyCount = data["replyCount"] as? Int ?? 0
        self.isEdited = data["isEdited"] as? Bool ?? false
        self.editedAt = editedAt
    }
    
    /// Convert to Firestore data
    func toFirestoreData() -> [String: Any] {
        var data: [String: Any] = [
            "banterId": banterId,
            "userId": userId,
            "username": username,
            "content": content,
            "timestamp": Timestamp(date: timestamp),
            "replyCount": replyCount,
            "isEdited": isEdited
        ]
        
        if let parentCommentId = parentCommentId {
            data["parentCommentId"] = parentCommentId
        }
        
        if let editedAt = editedAt {
            data["editedAt"] = Timestamp(date: editedAt)
        }
        
        return data
    }
    
    /// Check if this is a reply (has parent)
    var isReply: Bool {
        parentCommentId != nil
    }
    
    /// Relative time string
    var relativeTimeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
}

