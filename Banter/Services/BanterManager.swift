//
//  BanterManager.swift
//  Banter
//
//  Created by Noah Guarini on 11/6/25.
//

import Foundation
import Combine
import FirebaseFirestore
import FirebaseAuth

/// Manages banter posting, fetching, and event-driven interactions
@MainActor
class BanterManager: ObservableObject {
    static let shared = BanterManager()
    
    @Published var recentBanters: [BanterMoment] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let db = Firestore.firestore()
    private let storageManager = FirebaseStorageManager.shared
    private var banterListeners: [ListenerRegistration] = []
    
    private init() {}
    
    // MARK: - Post Banter
    
    /// Post a new banter moment with photo or video
    func postBanter(
        matchId: Int,
        matchEventId: String?,
        eventType: BanterEventType?,
        eventDescription: String?,
        eventTimestamp: Date,
        rivalTeam: String,
        score: String,
        minute: Int,
        mediaType: BanterMediaType,
        compositePhoto: Data?,
        frontPhoto: Data?,
        backPhoto: Data?,
        videoData: Data?,
        videoDuration: TimeInterval?,
        retakeCount: Int,
        caption: String?,
        targetFriendNames: [String]? = nil,
        scorePrediction: String? = nil,
        visibility: String = "friendsonly"
    ) async throws -> BanterMoment {
        
        guard let userId = Auth.auth().currentUser?.uid else {
            throw BanterError.notAuthenticated
        }
        
        // Get username from UserPreferences, or fetch from Firebase if not cached
        var username = UserPreferences.shared.username
        if username == nil {
            // Fallback: fetch from Firebase profile
            if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                username = profile.username
                UserPreferences.shared.username = profile.username
                print("✅ Fetched and cached username from Firebase: \(profile.username)")
            }
        }
        
        let banterId = UUID()
        let timestamp = Date()
        
        // Calculate timing metadata
        let captureDelay = timestamp.timeIntervalSince(eventTimestamp)
        let isOnTime = captureDelay <= 60
        let isLate = captureDelay > 60 && captureDelay <= 600  // Up to 10 minutes is "late"
        
        print("📤 Posting banter for match \(matchId), event: \(eventDescription ?? "none")")
        print("⏱️ Capture delay: \(Int(captureDelay))s, On-time: \(isOnTime), Late: \(isLate), Retakes: \(retakeCount)")
        
        // Upload media to Firebase Storage
        var compositePhotoUrl: String?
        var frontPhotoUrl: String?
        var backPhotoUrl: String?
        var videoUrl: String?
        
        if mediaType == .photo {
            // Upload composite with originals
            if let compositeData = compositePhoto,
               let frontData = frontPhoto,
               let backData = backPhoto {
                let urls = try await storageManager.uploadCompositeWithOriginals(
                    composite: compositeData,
                    front: frontData,
                    back: backData,
                    userId: userId,
                    momentId: banterId.uuidString
                )
                compositePhotoUrl = urls.compositeUrl
                frontPhotoUrl = urls.frontUrl
                backPhotoUrl = urls.backUrl
                print("✅ Composite with originals uploaded")
            }
        } else if mediaType == .video {
            if let videoData = videoData {
                videoUrl = try await storageManager.uploadVideo(
                    videoData,
                    userId: userId,
                    momentId: banterId.uuidString
                )
                print("✅ Video uploaded: \(videoUrl ?? "nil")")
            }
        }
        
        // Create banter moment
        let banter = BanterMoment(
            id: banterId,
            timestamp: timestamp,
            rivalTeam: rivalTeam,
            score: score,
            minute: minute,
            matchId: matchId,
            matchEventId: matchEventId,
            eventType: eventType,
            eventDescription: eventDescription,
            mediaType: mediaType,
            compositePhotoUrl: compositePhotoUrl,
            frontPhotoUrl: frontPhotoUrl,
            backPhotoUrl: backPhotoUrl,
            videoUrl: videoUrl,
            videoDuration: videoDuration,
            eventTimestamp: eventTimestamp,
            captureDelay: captureDelay,
            isOnTime: isOnTime,
            isLate: isLate,
            retakeCount: retakeCount,
            userId: userId,
            username: username,
            caption: caption,
            isPublic: visibility != "friendsonly",  // For backwards compatibility
            visibility: visibility,
            targetFriendNames: targetFriendNames,
            scorePrediction: scorePrediction
        )
        
        // Save to Firestore
        var banterData: [String: Any] = [
            "id": banter.id.uuidString,
            "timestamp": banter.timestamp,
            "rivalTeam": banter.rivalTeam,
            "score": banter.score,
            "minute": banter.minute,
            "matchId": banter.matchId,
            "mediaType": banter.mediaType.rawValue,
            "userId": userId, // Use the verified userId directly, not from banter struct
            "isPublic": banter.isPublic,
            "visibility": banter.visibility ?? "friendsonly"
        ]
        
        // Add optional fields only if they exist
        if let matchEventId = banter.matchEventId {
            banterData["matchEventId"] = matchEventId
        }
        if let eventType = banter.eventType {
            banterData["eventType"] = eventType.rawValue
        }
        if let eventDescription = banter.eventDescription {
            banterData["eventDescription"] = eventDescription
        }
        if let compositePhotoUrl = banter.compositePhotoUrl {
            banterData["compositePhotoUrl"] = compositePhotoUrl
        }
        if let frontPhotoUrl = banter.frontPhotoUrl {
            banterData["frontPhotoUrl"] = frontPhotoUrl
        }
        if let backPhotoUrl = banter.backPhotoUrl {
            banterData["backPhotoUrl"] = backPhotoUrl
        }
        if let eventTimestamp = banter.eventTimestamp {
            banterData["eventTimestamp"] = eventTimestamp
        }
        if let captureDelay = banter.captureDelay {
            banterData["captureDelay"] = captureDelay
        }
        banterData["isOnTime"] = banter.isOnTime
        banterData["isLate"] = banter.isLate
        banterData["retakeCount"] = banter.retakeCount
        if let videoUrl = banter.videoUrl {
            banterData["videoUrl"] = videoUrl
        }
        if let videoDuration = banter.videoDuration {
            banterData["videoDuration"] = videoDuration
        }
        if let username = banter.username {
            banterData["username"] = username
        }
        if let targetFriendNames = banter.targetFriendNames {
            banterData["targetFriendNames"] = targetFriendNames
        }
        if let caption = banter.caption {
            banterData["caption"] = caption
        }
        if let scorePrediction = banter.scorePrediction {
            banterData["scorePrediction"] = scorePrediction
        }
        
        print("📝 Saving banter to Firestore with userId: \(userId)")
        
        try await db.collection("banterMoments").document(banter.id.uuidString).setData(banterData)
        print("✅ Banter saved to Firestore: \(banter.id)")
        
        // Add to local store immediately for instant feed update
        BanterMomentStore.shared.moments.insert(banter, at: 0)
        print("✅ Banter added to local store")
        
        // Save to banterHistory for comeback tracking
        if let friendNames = targetFriendNames, !friendNames.isEmpty {
            let historyData: [String: Any] = [
                "userId": userId,
                "matchId": matchId,
                "targetFriendIds": targetFriendNames ?? [],
                "timestamp": timestamp,
                "scoreAtTime": score
            ]
            
            do {
                try await db.collection("banterHistory")
                    .document("\(userId)_\(matchId)")
                    .setData(historyData)
                print("✅ Banter history saved for comeback tracking")
            } catch {
                print("⚠️ Could not save banter history: \(error.localizedDescription)")
            }
        }
        
        // Increment banter count on the match event if applicable
        // Note: This might fail due to security rules (only Cloud Functions can write to matchEvents)
        // We ignore this error as it's not critical - the banter is already saved
        if let eventId = matchEventId {
            do {
                try await incrementEventBanterCount(eventId: eventId)
            } catch {
                print("⚠️ Could not increment event banter count (expected if not Cloud Function): \(error.localizedDescription)")
            }
        }
        
        return banter
    }
    
    // MARK: - Fetch Banters
    
    /// Fetch banters for a specific match event
    func fetchBantersForEvent(matchEventId: String) async throws -> [BanterMoment] {
        print("📥 Fetching banters for event: \(matchEventId)")
        
        let snapshot = try await db.collection("banterMoments")
            .whereField("matchEventId", isEqualTo: matchEventId)
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let banters = snapshot.documents.compactMap { doc -> BanterMoment? in
            return BanterMoment(from: doc.data())
        }
        
        print("✅ Fetched \(banters.count) banters for event")
        return banters
    }
    
    /// Fetch all banters for a specific match (across all events)
    func fetchBantersForMatch(matchId: Int) async throws -> [BanterMoment] {
        print("📥 Fetching all banters for match: \(matchId)")
        
        let snapshot = try await db.collection("banterMoments")
            .whereField("matchId", isEqualTo: matchId)
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let banters = snapshot.documents.compactMap { doc -> BanterMoment? in
            return BanterMoment(from: doc.data())
        }
        
        print("✅ Fetched \(banters.count) banters for match")
        return banters
    }
    
    /// Fetch recent banters from friends (for general feed)
    func fetchRecentBantersFromFriends(limit: Int = 50) async throws -> [BanterMoment] {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw BanterError.notAuthenticated
        }
        
        // Get friendships
        let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
        
        // Extract friend IDs from friendships
        let friendIds = friendships.compactMap { friendship -> String? in
            let userId1 = friendship["userId1"] as? String
            let userId2 = friendship["userId2"] as? String
            // Return the ID that's not the current user
            return userId1 == userId ? userId2 : userId1
        }
        
        // Create list of all user IDs to fetch (friends + current user)
        var allUserIds = friendIds
        allUserIds.append(userId)  // Include current user's own banters!
        
        
        // Fetch banters from friends + self (Firestore 'in' limit is 10)
        var allBanters: [BanterMoment] = []
        let batches = allUserIds.chunked(into: 10)
        
        for batch in batches {
            let snapshot = try await db.collection("banterMoments")
                .whereField("userId", in: batch)
                .order(by: "timestamp", descending: true)
                .limit(to: limit)
                .getDocuments()
            
            let banters = snapshot.documents.compactMap { doc -> BanterMoment? in
                return BanterMoment(from: doc.data())
            }
            
            allBanters.append(contentsOf: banters)
        }
        
        // Sort by timestamp and limit
        let sortedBanters = allBanters
            .sorted { $0.timestamp > $1.timestamp }
            .prefix(limit)
        
        print("✅ Fetched \(sortedBanters.count) banters from \(friendIds.count) friends")
        return Array(sortedBanters)
    }
    
    /// Fetch user's own banters
    func fetchUserBanters(userId: String, limit: Int = 50) async throws -> [BanterMoment] {
        print("📥 Fetching banters for user: \(userId)")
        
        let snapshot = try await db.collection("banterMoments")
            .whereField("userId", isEqualTo: userId)
            .order(by: "timestamp", descending: true)
            .limit(to: limit)
            .getDocuments()
        
        let banters = snapshot.documents.compactMap { doc -> BanterMoment? in
            return BanterMoment(from: doc.data())
        }
        
        print("✅ Fetched \(banters.count) banters for user")
        return banters
    }
    
    // MARK: - Delete Banter
    
    /// Delete a banter post (only owner can delete)
    func deleteBanter(momentId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw BanterError.notAuthenticated
        }
        
        // Get the banter document to verify ownership
        let docRef = db.collection("banterMoments").document(momentId)
        let doc = try await docRef.getDocument()
        
        guard doc.exists else {
            throw BanterError.invalidData
        }
        
        guard let data = doc.data(),
              let ownerId = data["userId"] as? String,
              ownerId == userId else {
            throw BanterError.notAuthorized
        }
        
        // Delete associated photos from storage
        if let frontURL = data["frontPhotoURL"] as? String {
            try? await storageManager.deleteFile(at: frontURL)
        }
        if let backURL = data["backPhotoURL"] as? String {
            try? await storageManager.deleteFile(at: backURL)
        }
        if let compositeURL = data["compositePhotoURL"] as? String {
            try? await storageManager.deleteFile(at: compositeURL)
        }
        
        // Delete the banter document
        try await docRef.delete()
        
        // Also delete associated votes
        let votesSnapshot = try await db.collection("votes")
            .whereField("banterId", isEqualTo: momentId)
            .getDocuments()
        
        for voteDoc in votesSnapshot.documents {
            try await voteDoc.reference.delete()
        }
        
        // Also delete associated comments
        let commentsSnapshot = try await db.collection("comments")
            .whereField("banterId", isEqualTo: momentId)
            .getDocuments()
        
        for commentDoc in commentsSnapshot.documents {
            try await commentDoc.reference.delete()
        }
        
        print("✅ Deleted banter: \(momentId)")
    }
    
    // MARK: - Real-time Listeners
    
    /// Listen for new banters for a specific event
    func listenForEventBanters(matchEventId: String, onUpdate: @escaping ([BanterMoment]) -> Void) {
        print("👂 Starting real-time listener for event banters: \(matchEventId)")
        
        let listener = db.collection("banterMoments")
            .whereField("matchEventId", isEqualTo: matchEventId)
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    print("❌ Error listening for banters: \(error)")
                    return
                }
                
                guard let documents = snapshot?.documents else {
                    print("⚠️ No banters found")
                    onUpdate([])
                    return
                }
                
                let banters = documents.compactMap { BanterMoment(from: $0.data()) }
                print("📥 Received \(banters.count) banters in real-time")
                onUpdate(banters)
            }
        
        banterListeners.append(listener)
    }
    
    /// Stop all real-time listeners
    func stopListening() {
        print("🛑 Stopping \(banterListeners.count) banter listeners")
        banterListeners.forEach { $0.remove() }
        banterListeners.removeAll()
    }
    
    // MARK: - Helper Methods
    
    /// Increment the banter count on a match event
    private func incrementEventBanterCount(eventId: String) async throws {
        let eventRef = db.collection("matchEvents").document(eventId)
        try await eventRef.updateData([
            "banterCount": FieldValue.increment(Int64(1))
        ])
        print("✅ Incremented banter count for event: \(eventId)")
    }
    
    /// Check if a banter can still be posted (within 10-minute window)
    func canPostBanter(for event: MatchEvent) -> Bool {
        let timeElapsed = Date().timeIntervalSince(event.timestamp)
        let tenMinutes: TimeInterval = 10 * 60
        return timeElapsed <= tenMinutes
    }
    
    /// Get time remaining to post banter
    func timeRemainingToPost(for event: MatchEvent) -> TimeInterval {
        let tenMinutes: TimeInterval = 10 * 60
        let timeElapsed = Date().timeIntervalSince(event.timestamp)
        return max(0, tenMinutes - timeElapsed)
    }
}

// MARK: - Errors

enum BanterError: LocalizedError {
    case notAuthenticated
    case uploadFailed
    case invalidData
    case notAuthorized
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be signed in to post banter"
        case .uploadFailed:
            return "Failed to upload media"
        case .invalidData:
            return "Invalid banter data"
        case .notAuthorized:
            return "You can only delete your own banters"
        }
    }
}
