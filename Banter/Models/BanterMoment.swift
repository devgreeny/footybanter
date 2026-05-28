//
//  BanterMoment.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import SwiftUI
import FirebaseFirestore

/// Type of match event that triggered the banter
enum BanterEventType: String, Codable {
    case goal
    case card
    case substitution
    case var_
    case finalWhistle
}

/// Type of media captured for the banter
enum BanterMediaType: String, Codable {
    case photo
    case video
}

/// Represents a captured Banter moment tied to a specific match event
struct BanterMoment: Identifiable, Codable, Hashable {
    let id: UUID
    let timestamp: Date
    let rivalTeam: String
    let score: String
    let minute: Int
    let matchId: Int
    
    // Event-specific fields
    let matchEventId: String?          // Links to specific event (e.g., "1234567_goal_45")
    let eventType: BanterEventType?    // goal, card, sub, var, finalWhistle
    let eventDescription: String?      // "Goal by Bukayo Saka, Assisted by Havertz"
    
    // Media type
    let mediaType: BanterMediaType     // photo or video
    
    // Legacy: local file paths (for backwards compatibility)
    let frontPhotoPath: String?
    let backPhotoPath: String?
    
    // Firebase: photo URLs
    let compositePhotoUrl: String?     // NEW: Single composite image (back + front PIP)
    let frontPhotoUrl: String?         // Original front photo (for flexibility)
    let backPhotoUrl: String?          // Original back photo (for flexibility)
    
    // Video support
    let videoUrl: String?
    let videoDuration: TimeInterval?   // For playback control
    
    // NEW: Timing metadata
    let eventTimestamp: Date?          // When the match event occurred
    let captureDelay: TimeInterval?    // Seconds between event and capture
    let isOnTime: Bool                 // Captured within first 60 seconds
    let isLate: Bool                   // Captured 60-180 seconds (after 60s)
    
    // NEW: Retake tracking
    let retakeCount: Int               // Number of retakes (max 3)
    
    // Social features
    let userId: String?
    let username: String?
    let caption: String?
    let isPublic: Bool  // For backwards compatibility
    let visibility: String?  // "friendsOnly", "public", or "both"
    
    // NEW: Target friend(s) being bantered
    let targetFriendIds: [String]?     // Array of friend user IDs
    let targetFriendNames: [String]?   // Array of friend usernames
    
    // NEW: Pre-match score prediction
    let scorePrediction: String?       // User's predicted score (e.g., "2-1") for pre-match banter
    
    // Voting stats
    let upvotes: Int
    let downvotes: Int
    let voteScore: Int                 // upvotes - downvotes
    
    // Comment count
    let commentCount: Int
    
    init(id: UUID = UUID(),
         timestamp: Date = Date(),
         rivalTeam: String,
         score: String,
         minute: Int,
         matchId: Int,
         matchEventId: String? = nil,
         eventType: BanterEventType? = nil,
         eventDescription: String? = nil,
         mediaType: BanterMediaType = .photo,
         frontPhotoPath: String? = nil,
         backPhotoPath: String? = nil,
         compositePhotoUrl: String? = nil,
         frontPhotoUrl: String? = nil,
         backPhotoUrl: String? = nil,
         videoUrl: String? = nil,
         videoDuration: TimeInterval? = nil,
         eventTimestamp: Date? = nil,
         captureDelay: TimeInterval? = nil,
         isOnTime: Bool = false,
         isLate: Bool = false,
         retakeCount: Int = 0,
         userId: String? = nil,
         username: String? = nil,
         caption: String? = nil,
         isPublic: Bool = true,
         visibility: String? = nil,
         targetFriendIds: [String]? = nil,
         targetFriendNames: [String]? = nil,
         scorePrediction: String? = nil,
         upvotes: Int = 0,
         downvotes: Int = 0,
         voteScore: Int = 0,
         commentCount: Int = 0) {
        self.id = id
        self.timestamp = timestamp
        self.rivalTeam = rivalTeam
        self.score = score
        self.minute = minute
        self.matchId = matchId
        self.matchEventId = matchEventId
        self.eventType = eventType
        self.eventDescription = eventDescription
        self.mediaType = mediaType
        self.frontPhotoPath = frontPhotoPath
        self.backPhotoPath = backPhotoPath
        self.compositePhotoUrl = compositePhotoUrl
        self.frontPhotoUrl = frontPhotoUrl
        self.backPhotoUrl = backPhotoUrl
        self.videoUrl = videoUrl
        self.videoDuration = videoDuration
        self.eventTimestamp = eventTimestamp
        self.captureDelay = captureDelay
        self.isOnTime = isOnTime
        self.isLate = isLate
        self.retakeCount = retakeCount
        self.userId = userId
        self.username = username
        self.caption = caption
        self.isPublic = isPublic
        self.visibility = visibility
        self.targetFriendIds = targetFriendIds
        self.targetFriendNames = targetFriendNames
        self.scorePrediction = scorePrediction
        self.upvotes = upvotes
        self.downvotes = downvotes
        self.voteScore = voteScore
        self.commentCount = commentCount
    }
    
    /// Initialize from Firestore data
    init?(from data: [String: Any]) {
        guard let idString = data["id"] as? String,
              let id = UUID(uuidString: idString),
              let rivalTeam = data["rivalTeam"] as? String,
              let score = data["score"] as? String,
              let minute = data["minute"] as? Int,
              let matchId = data["matchId"] as? Int else {
            print("⚠️ Failed to parse banter: missing required fields")
            if let idStr = data["id"] as? String {
                print("   ID: \(idStr) - UUID valid: \(UUID(uuidString: idStr) != nil)")
            }
            return nil
        }
        
        // Parse timestamp (handle both Date and Firestore Timestamp)
        let timestamp: Date
        if let date = data["timestamp"] as? Date {
            timestamp = date
        } else if let firestoreTimestamp = data["timestamp"] as? Timestamp {
            timestamp = firestoreTimestamp.dateValue()
        } else {
            print("⚠️ Failed to parse banter: invalid timestamp")
            return nil
        }
        
        // Parse mediaType with fallback to photo for backwards compatibility
        let mediaTypeString = data["mediaType"] as? String
        let mediaType = mediaTypeString.flatMap { BanterMediaType(rawValue: $0) } ?? .photo
        
        // Parse eventType if present
        let eventTypeString = data["eventType"] as? String
        let eventType = eventTypeString.flatMap { BanterEventType(rawValue: $0) }
        
        self.id = id
        self.timestamp = timestamp
        self.rivalTeam = rivalTeam
        self.score = score
        self.minute = minute
        self.matchId = matchId
        self.matchEventId = data["matchEventId"] as? String
        self.eventType = eventType
        self.eventDescription = data["eventDescription"] as? String
        self.mediaType = mediaType
        self.frontPhotoPath = nil
        self.backPhotoPath = nil
        self.compositePhotoUrl = data["compositePhotoUrl"] as? String
        self.frontPhotoUrl = data["frontPhotoUrl"] as? String
        self.backPhotoUrl = data["backPhotoUrl"] as? String
        self.videoUrl = data["videoUrl"] as? String
        self.videoDuration = data["videoDuration"] as? TimeInterval
        self.eventTimestamp = data["eventTimestamp"] as? Date
        self.captureDelay = data["captureDelay"] as? TimeInterval
        self.isOnTime = data["isOnTime"] as? Bool ?? false
        self.isLate = data["isLate"] as? Bool ?? false
        self.retakeCount = data["retakeCount"] as? Int ?? 0
        self.userId = data["userId"] as? String
        self.username = data["username"] as? String
        self.caption = data["caption"] as? String
        self.isPublic = data["isPublic"] as? Bool ?? true
        self.visibility = data["visibility"] as? String
        self.targetFriendIds = data["targetFriendIds"] as? [String]
        self.targetFriendNames = data["targetFriendNames"] as? [String]
        self.scorePrediction = data["scorePrediction"] as? String
        self.upvotes = data["upvotes"] as? Int ?? 0
        self.downvotes = data["downvotes"] as? Int ?? 0
        self.voteScore = data["voteScore"] as? Int ?? 0
        self.commentCount = data["commentCount"] as? Int ?? 0
    }
    
    // MARK: - Photo Management
    
    /// Get the full URL for the front photo (local legacy)
    var frontPhotoURL: URL? {
        guard let path = frontPhotoPath else { return nil }
        return BanterMoment.photoDirectory?.appendingPathComponent(path)
    }
    
    /// Get the full URL for the back photo (local legacy)
    var backPhotoURL: URL? {
        guard let path = backPhotoPath else { return nil }
        return BanterMoment.photoDirectory?.appendingPathComponent(path)
    }
    
    /// Load front photo as UIImage (supports both local and Firebase)
    func loadFrontPhoto() async -> UIImage? {
        // Try Firebase URL first
        if let urlString = frontPhotoUrl {
            do {
                return try await FirebaseStorageManager.shared.downloadPhoto(from: urlString)
            } catch {
                print("⚠️ Failed to load Firebase photo: \(error)")
            }
        }
        
        // Fallback to local storage
        guard let url = frontPhotoURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }
    
    /// Load back photo as UIImage (supports both local and Firebase)
    func loadBackPhoto() async -> UIImage? {
        // Try Firebase URL first
        if let urlString = backPhotoUrl {
            do {
                return try await FirebaseStorageManager.shared.downloadPhoto(from: urlString)
            } catch {
                print("⚠️ Failed to load Firebase photo: \(error)")
            }
        }
        
        // Fallback to local storage
        guard let url = backPhotoURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }
    
    /// Legacy synchronous methods (for backwards compatibility)
    func loadFrontPhotoSync() -> UIImage? {
        guard let url = frontPhotoURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }
    
    func loadBackPhotoSync() -> UIImage? {
        guard let url = backPhotoURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }
    
    /// Display text for the match context
    var matchContext: String {
        "\(rivalTeam) \(score) (\(minute)')"
    }
    
    /// Relative time string (e.g., "2 hours ago")
    var relativeTimeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    // MARK: - Static Helpers
    
    /// Directory for storing Banter photos
    static var photoDirectory: URL? {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        let banterDirectory = documentsDirectory.appendingPathComponent("BanterMoments", isDirectory: true)
        
        // Create directory if it doesn't exist
        if !FileManager.default.fileExists(atPath: banterDirectory.path) {
            try? FileManager.default.createDirectory(at: banterDirectory, withIntermediateDirectories: true, attributes: nil)
        }
        
        return banterDirectory
    }
    
    /// Save a photo to disk and return the filename
    static func savePhoto(_ image: UIImage, momentId: UUID, type: String) -> String? {
        guard let photoDirectory = photoDirectory,
              let imageData = image.jpegData(compressionQuality: 0.8) else {
            return nil
        }
        
        let filename = "\(momentId.uuidString)_\(type).jpg"
        let fileURL = photoDirectory.appendingPathComponent(filename)
        
        do {
            try imageData.write(to: fileURL)
            return filename
        } catch {
            print("❌ Error saving photo: \(error)")
            return nil
        }
    }
    
    /// Delete photos (both local and Firebase)
    func deletePhotos() async {
        // Delete local photos
        if let frontURL = frontPhotoURL {
            try? FileManager.default.removeItem(at: frontURL)
        }
        if let backURL = backPhotoURL {
            try? FileManager.default.removeItem(at: backURL)
        }
        
        // Delete Firebase photos
        if let userId = userId {
            try? await FirebaseStorageManager.shared.deleteMomentPhotos(userId: userId, momentId: id.uuidString)
        }
    }
    
    /// Delete photos synchronously (legacy support)
    func deletePhotosSync() {
        if let frontURL = frontPhotoURL {
            try? FileManager.default.removeItem(at: frontURL)
        }
        if let backURL = backPhotoURL {
            try? FileManager.default.removeItem(at: backURL)
        }
    }
}

