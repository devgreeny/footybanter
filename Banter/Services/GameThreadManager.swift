//
//  GameThreadManager.swift
//  Banter
//
//  Manages game thread messages for match-based friend discussions
//

import Foundation
import Combine
import FirebaseFirestore
import FirebaseAuth

@MainActor
class GameThreadManager: ObservableObject {
    static let shared = GameThreadManager()
    
    @Published var messages: [Int: [GameThreadMessage]] = [:]  // matchId -> messages
    @Published var isLoading = false
    @Published var friendsInThread: [Int: [Friend]] = [:]  // matchId -> friends watching
    
    private let db = Firestore.firestore()
    private var listeners: [Int: ListenerRegistration] = [:]
    
    private init() {}
    
    // MARK: - Post Message
    
    /// Post a new message to a game thread
    func postMessage(
        matchId: Int,
        content: String,
        mentionedUsernames: [String] = []
    ) async throws -> GameThreadMessage {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw GameThreadError.notAuthenticated
        }
        
        // Get user profile for username and team
        let username = UserPreferences.shared.username ?? "Anonymous"
        var userTeamId: Int? = nil
        var userTeamName: String? = nil
        
        if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
            userTeamId = profile.mainTeam.id
            userTeamName = profile.mainTeam.name
        }
        
        // Resolve mentioned usernames to user IDs
        let mentionedUserIds = await resolveMentionedUserIds(usernames: mentionedUsernames)
        
        // Create message
        let message = GameThreadMessage(
            matchId: matchId,
            userId: userId,
            username: username,
            content: content,
            mentionedUserIds: mentionedUserIds,
            mentionedUsernames: mentionedUsernames,
            userTeamId: userTeamId,
            userTeamName: userTeamName
        )
        
        // Save to Firestore
        let messageData = message.toFirestoreData()
        try await db.collection("gameThreads")
            .document("\(matchId)")
            .collection("messages")
            .document(message.id)
            .setData(messageData)
        
        // Update thread metadata
        try await updateThreadMetadata(matchId: matchId)
        
        print("✅ Game thread message posted for match \(matchId)")
        return message
    }
    
    // MARK: - Fetch Messages
    
    /// Fetch messages for a game thread
    func fetchMessages(matchId: Int, limit: Int = 100) async throws -> [GameThreadMessage] {
        print("📥 Fetching game thread messages for match: \(matchId)")
        
        let snapshot = try await db.collection("gameThreads")
            .document("\(matchId)")
            .collection("messages")
            .order(by: "timestamp", descending: false)
            .limit(to: limit)
            .getDocuments()
        
        let fetchedMessages = snapshot.documents.compactMap { doc in
            GameThreadMessage(from: doc.data(), id: doc.documentID)
        }
        
        // Update local cache
        messages[matchId] = fetchedMessages
        
        print("✅ Fetched \(fetchedMessages.count) messages")
        return fetchedMessages
    }
    
    // MARK: - Real-time Listening
    
    /// Start listening to a game thread for real-time updates
    func startListening(matchId: Int, onUpdate: @escaping ([GameThreadMessage]) -> Void) {
        // Remove existing listener if any
        stopListening(matchId: matchId)
        
        print("👂 Starting real-time listener for game thread: \(matchId)")
        
        let listener = db.collection("gameThreads")
            .document("\(matchId)")
            .collection("messages")
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { [weak self] snapshot, error in
                // Ensure we run on main thread
                Task { @MainActor in
                    if let error = error {
                        print("❌ Game thread listener error: \(error)")
                        // Still call the callback to stop loading spinner
                        onUpdate([])
                        return
                    }
                    
                    guard let documents = snapshot?.documents else {
                        print("📥 No documents in snapshot, returning empty")
                        onUpdate([])
                        return
                    }
                    
                    let messages = documents.compactMap { doc in
                        GameThreadMessage(from: doc.data(), id: doc.documentID)
                    }
                    
                    // Update local cache
                    self?.messages[matchId] = messages
                    
                    print("📥 Received \(messages.count) messages in real-time")
                    onUpdate(messages)
                }
            }
        
        listeners[matchId] = listener
    }
    
    /// Stop listening to a specific game thread
    func stopListening(matchId: Int) {
        listeners[matchId]?.remove()
        listeners.removeValue(forKey: matchId)
    }
    
    /// Stop all listeners
    func stopAllListeners() {
        listeners.values.forEach { $0.remove() }
        listeners.removeAll()
    }
    
    // MARK: - Friends in Thread
    
    /// Get friends who are watching this match (have connection to teams)
    func fetchFriendsForMatch(matchId: Int, homeTeamName: String, awayTeamName: String) async throws -> [Friend] {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw GameThreadError.notAuthenticated
        }
        
        // Get all friends
        let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
        let friendIds = friendships.compactMap { friendship -> String? in
            let userId1 = friendship["userId1"] as? String
            let userId2 = friendship["userId2"] as? String
            return userId1 == userId ? userId2 : userId1
        }
        
        var relevantFriends: [Friend] = []
        
        for friendId in friendIds {
            guard let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: friendId) else {
                continue
            }
            
            // Check if friend has connection to this match
            let hasConnection = checkMatchConnection(
                profile: profile,
                homeTeamName: homeTeamName,
                awayTeamName: awayTeamName
            )
            
            if hasConnection {
                let friend = Friend(
                    id: friendId,
                    username: profile.username,
                    selectedTeamId: profile.mainTeam.id,
                    selectedTeamName: profile.mainTeam.name
                )
                relevantFriends.append(friend)
            }
        }
        
        // Update cache
        friendsInThread[matchId] = relevantFriends
        
        print("✅ Found \(relevantFriends.count) friends watching match \(matchId)")
        return relevantFriends
    }
    
    /// Get taggable friends (friends watching this match)
    func getTaggableFriends(matchId: Int) -> [Friend] {
        return friendsInThread[matchId] ?? []
    }
    
    // MARK: - Delete Message
    
    /// Delete a message (owner only)
    func deleteMessage(messageId: String, matchId: Int) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw GameThreadError.notAuthenticated
        }
        
        // Verify ownership
        let doc = try await db.collection("gameThreads")
            .document("\(matchId)")
            .collection("messages")
            .document(messageId)
            .getDocument()
        
        guard let data = doc.data(),
              let messageUserId = data["userId"] as? String,
              messageUserId == userId else {
            throw GameThreadError.unauthorized
        }
        
        // Delete message
        try await db.collection("gameThreads")
            .document("\(matchId)")
            .collection("messages")
            .document(messageId)
            .delete()
        
        print("✅ Deleted message: \(messageId)")
    }
    
    // MARK: - Thread Activity
    
    /// Check if a thread is active for this match
    func isThreadActive(match: Match) -> Bool {
        return GameThreadInfo.isThreadActive(
            matchTimestamp: match.timestamp,
            matchStatus: match.fixture.status.short
        )
    }
    
    /// Get thread metadata
    func getThreadInfo(matchId: Int) async throws -> (messageCount: Int, lastActivity: Date?) {
        let snapshot = try await db.collection("gameThreads")
            .document("\(matchId)")
            .getDocument()
        
        guard let data = snapshot.data() else {
            return (0, nil)
        }
        
        let messageCount = data["messageCount"] as? Int ?? 0
        var lastActivity: Date? = nil
        
        if let timestamp = data["lastActivity"] as? Timestamp {
            lastActivity = timestamp.dateValue()
        }
        
        return (messageCount, lastActivity)
    }
    
    // MARK: - Helper Methods
    
    /// Update thread metadata (message count, last activity)
    private func updateThreadMetadata(matchId: Int) async throws {
        try await db.collection("gameThreads")
            .document("\(matchId)")
            .setData([
                "matchId": matchId,
                "messageCount": FieldValue.increment(Int64(1)),
                "lastActivity": FieldValue.serverTimestamp()
            ], merge: true)
    }
    
    /// Resolve usernames to user IDs for mentions
    private func resolveMentionedUserIds(usernames: [String]) async -> [String] {
        var userIds: [String] = []
        
        for username in usernames {
            // Query users by username
            let snapshot = try? await db.collection("users")
                .whereField("username", isEqualTo: username)
                .limit(to: 1)
                .getDocuments()
            
            if let doc = snapshot?.documents.first {
                userIds.append(doc.documentID)
            }
        }
        
        return userIds
    }
    
    /// Check if a user profile has connection to match teams
    private func checkMatchConnection(
        profile: EnhancedUserProfile,
        homeTeamName: String,
        awayTeamName: String
    ) -> Bool {
        // Check main team
        if profile.mainTeam.name == homeTeamName || profile.mainTeam.name == awayTeamName {
            return true
        }
        
        // Check liked teams
        for team in profile.likedTeams {
            if team.name == homeTeamName || team.name == awayTeamName {
                return true
            }
        }
        
        // Check hated teams
        for team in profile.hatedTeams {
            if team.name == homeTeamName || team.name == awayTeamName {
                return true
            }
        }
        
        return false
    }
    
    /// Clear local cache
    func clearCache() {
        messages.removeAll()
        friendsInThread.removeAll()
    }
}

// MARK: - Errors

enum GameThreadError: LocalizedError {
    case notAuthenticated
    case unauthorized
    case threadNotFound
    case threadInactive
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be signed in to participate"
        case .unauthorized:
            return "You don't have permission to do this"
        case .threadNotFound:
            return "Game thread not found"
        case .threadInactive:
            return "This game thread is no longer active"
        }
    }
}

