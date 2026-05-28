//
//  FirebaseManager.swift
//  Banter
//
//  Firebase backend integration for social features
//

import Foundation
import FirebaseCore
import FirebaseFirestore
import FirebaseAuth

enum FirebaseError: Error {
    case notAuthenticated
    case saveFailed(String)
    case fetchFailed(String)
    case deleteFailed(String)
    case invalidData
    
    var localizedDescription: String {
        switch self {
        case .notAuthenticated:
            return "User is not authenticated with Firebase"
        case .saveFailed(let message):
            return "Failed to save: \(message)"
        case .fetchFailed(let message):
            return "Failed to fetch: \(message)"
        case .deleteFailed(let message):
            return "Failed to delete: \(message)"
        case .invalidData:
            return "Invalid data format"
        }
    }
}

enum AuthError: LocalizedError {
    case weakPassword
    case signUpFailed(String)
    case userNotFound
    case wrongPassword
    case invalidCredentials
    case signInFailed(String)
    case signOutFailed
    
    var errorDescription: String? {
        switch self {
        case .weakPassword:
            return "Password must be at least 6 characters"
        case .signUpFailed(let message):
            return message
        case .userNotFound:
            return "No account found with this email"
        case .wrongPassword:
            return "Incorrect password"
        case .invalidCredentials:
            return "Invalid email or password"
        case .signInFailed(let message):
            return message
        case .signOutFailed:
            return "Failed to sign out"
        }
    }
}

class FirebaseManager {
    static let shared = FirebaseManager()
    
    private let db: Firestore
    private let auth: Auth
    
    var currentUserId: String? {
        auth.currentUser?.uid
    }
    
    private init() {
        // Firebase should be configured in BanterApp.swift
        self.db = Firestore.firestore()
        self.auth = Auth.auth()
    }
    
    // MARK: - Authentication
    
    /// Sign up with email and password
    func signUpWithEmail(email: String, password: String, username: String) async throws -> String {
        print("🔐 Signing up user: \(username) with email: \(email)...")
        
        do {
            let result = try await auth.createUser(withEmail: email, password: password)
            let userId = result.user.uid
            print("✅ Account created with user ID: \(userId)")
            return userId
        } catch let error as NSError {
            print("❌ Sign up failed: \(error.localizedDescription)")
            
            // Map Firebase Auth errors to user-friendly messages
            if error.code == AuthErrorCode.emailAlreadyInUse.rawValue {
                throw AuthError.signUpFailed("This email is already in use")
            } else if error.code == AuthErrorCode.weakPassword.rawValue {
                throw AuthError.weakPassword
            } else if error.code == AuthErrorCode.invalidEmail.rawValue {
                throw AuthError.signUpFailed("Please enter a valid email address")
            } else {
                throw AuthError.signUpFailed(error.localizedDescription)
            }
        }
    }
    
    /// Sign in with email and password
    func signInWithEmail(email: String, password: String) async throws -> String {
        print("🔐 Signing in with email: \(email)...")
        
        do {
            let result = try await auth.signIn(withEmail: email, password: password)
            let userId = result.user.uid
            print("✅ Signed in with user ID: \(userId)")
            return userId
        } catch let error as NSError {
            print("❌ Sign in failed: \(error.localizedDescription)")
            
            // Map Firebase Auth errors to user-friendly messages
            if error.code == AuthErrorCode.userNotFound.rawValue {
                throw AuthError.userNotFound
            } else if error.code == AuthErrorCode.wrongPassword.rawValue {
                throw AuthError.wrongPassword
            } else if error.code == AuthErrorCode.invalidCredential.rawValue {
                throw AuthError.invalidCredentials
            } else {
                throw AuthError.signInFailed(error.localizedDescription)
            }
        }
    }
    
    /// Send password reset email
    func sendPasswordResetEmail(email: String) async throws {
        print("🔐 Sending password reset email to: \(email)...")
        
        do {
            try await auth.sendPasswordReset(withEmail: email)
            print("✅ Password reset email sent")
        } catch let error as NSError {
            print("❌ Password reset failed: \(error.localizedDescription)")
            if error.code == AuthErrorCode.userNotFound.rawValue {
                throw AuthError.userNotFound
            } else {
                throw AuthError.signInFailed(error.localizedDescription)
            }
        }
    }
    
    /// Sign out from Firebase
    func signOut() throws {
        print("🔐 Signing out from Firebase...")
        
        do {
            try auth.signOut()
            print("✅ Signed out successfully")
        } catch {
            print("❌ Sign out failed: \(error)")
            throw AuthError.signOutFailed
        }
    }
    
    /// Check if user is authenticated
    func isAuthenticated() -> Bool {
        return auth.currentUser != nil
    }
    
    /// Get current user ID (returns nil if not authenticated)
    func getCurrentUserId() -> String? {
        return currentUserId
    }
    
    /// Get current user ID (throws if not authenticated)
    func requireUserId() throws -> String {
        guard let userId = currentUserId else {
            throw FirebaseError.notAuthenticated
        }
        return userId
    }
    
    /// Add auth state change listener
    func addAuthStateListener(_ callback: @escaping (String?) -> Void) -> AuthStateDidChangeListenerHandle {
        return auth.addStateDidChangeListener { _, user in
            callback(user?.uid)
        }
    }
    
    /// Remove auth state change listener
    func removeAuthStateListener(_ handle: AuthStateDidChangeListenerHandle) {
        auth.removeStateDidChangeListener(handle)
    }
    
    // MARK: - User Profile Management
    
    /// Create or update user profile
    func saveUserProfile(userId: String, username: String, selectedTeamId: Int, selectedTeamName: String, customRivals: [String] = []) async throws {
        print("☁️ Saving user profile for \(username)...")
        
        let userRef = db.collection("users").document(userId)
        let data: [String: Any] = [
            "username": username,
            "selectedTeamId": selectedTeamId,
            "selectedTeamName": selectedTeamName,
            "customRivals": customRivals,
            "createdAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp()
        ]
        
        do {
            try await userRef.setData(data, merge: true)
            print("✅ User profile saved")
        } catch {
            print("❌ Failed to save user profile: \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Fetch user profile
    func fetchUserProfile(userId: String) async throws -> [String: Any]? {
        do {
            let document = try await db.collection("users").document(userId).getDocument()
            
            if document.exists, var data = document.data() {
                // Always include the document ID
                data["id"] = document.documentID
                return data
            } else {
                return nil
            }
        } catch {
            print("❌ Failed to fetch user profile: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Search users by username (for friend search)
    func searchUsers(username: String) async throws -> [[String: Any]] {
        print("🔍 Searching for users with username: \(username)...")
        
        do {
            let query = db.collection("users")
                .whereField("username", isGreaterThanOrEqualTo: username)
                .whereField("username", isLessThan: username + "\u{f8ff}")
                .limit(to: 20)
            
            let snapshot = try await query.getDocuments()
            let users = snapshot.documents.map { doc in
                var data = doc.data()
                data["id"] = doc.documentID
                return data
            }
            
            print("✅ Found \(users.count) users")
            return users
        } catch {
            print("❌ Failed to search users: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Moments Management
    
    /// Save moment metadata to Firestore
    func saveMoment(momentId: String, userId: String, matchId: Int, minute: Int, frontPhotoUrl: String, backPhotoUrl: String, rivalTeam: String, score: String, caption: String? = nil) async throws {
        print("☁️ Saving moment metadata...")
        
        let momentRef = db.collection("banterMoments").document(momentId)
        var data: [String: Any] = [
            "userId": userId,
            "matchId": matchId,
            "minute": minute,
            "timestamp": FieldValue.serverTimestamp(),
            "frontPhotoUrl": frontPhotoUrl,
            "backPhotoUrl": backPhotoUrl,
            "rivalTeam": rivalTeam,
            "score": score
        ]
        
        if let caption = caption {
            data["caption"] = caption
        }
        
        do {
            try await momentRef.setData(data)
            print("✅ Moment metadata saved")
        } catch {
            print("❌ Failed to save moment: \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Fetch user's moments
    func fetchUserMoments(userId: String) async throws -> [[String: Any]] {
        print("☁️ Fetching moments for user \(userId)...")
        
        do {
            let query = db.collection("banterMoments")
                .whereField("userId", isEqualTo: userId)
                .order(by: "timestamp", descending: true)
            
            let snapshot = try await query.getDocuments()
            let moments = snapshot.documents.map { doc in
                var data = doc.data()
                data["id"] = doc.documentID
                return data
            }
            
            print("✅ Found \(moments.count) moments")
            return moments
        } catch {
            print("❌ Failed to fetch moments: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch ALL moments for a specific match (from all users)
    func fetchAllMatchMoments(matchId: Int) async throws -> [[String: Any]] {
        print("☁️ Fetching ALL moments for match \(matchId)...")
        
        do {
            let query = db.collection("banterMoments")
                .whereField("matchId", isEqualTo: matchId)
                .order(by: "minute")
            
            let snapshot = try await query.getDocuments()
            let moments = snapshot.documents.map { doc in
                var data = doc.data()
                data["id"] = doc.documentID
                return data
            }
            
            print("✅ Fetched \(moments.count) moments for match \(matchId)")
            return moments
            
        } catch {
            print("❌ Failed to fetch moments for match \(matchId): \(error)")
            throw error
        }
    }
    
    /// Fetch moments for a specific match (for timeline view)
    func fetchMatchMoments(matchId: Int, friendIds: [String]) async throws -> [[String: Any]] {
        print("☁️ Fetching moments for match \(matchId) from friends...")
        
        guard !friendIds.isEmpty else {
            print("📭 No friends to fetch moments from")
            return []
        }
        
        do {
            // Firestore 'in' queries are limited to 10 items, so we need to batch
            let batches = friendIds.chunked(into: 10)
            var allMoments: [[String: Any]] = []
            
            for batch in batches {
                let query = db.collection("banterMoments")
                    .whereField("matchId", isEqualTo: matchId)
                    .whereField("userId", in: batch)
                    .order(by: "minute")
                
                let snapshot = try await query.getDocuments()
                let moments = snapshot.documents.map { doc in
                    var data = doc.data()
                    data["id"] = doc.documentID
                    return data
                }
                
                allMoments.append(contentsOf: moments)
            }
            
            print("✅ Found \(allMoments.count) moments from friends")
            return allMoments
        } catch {
            print("❌ Failed to fetch match moments: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Delete moment
    func deleteMoment(momentId: String) async throws {
        print("☁️ Deleting moment \(momentId)...")
        
        do {
            try await db.collection("banterMoments").document(momentId).delete()
            print("✅ Moment deleted")
        } catch {
            print("❌ Failed to delete moment: \(error)")
            throw FirebaseError.deleteFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Friendship Management
    
    /// Send friend request
    func sendFriendRequest(fromUserId: String, toUserId: String) async throws {
        print("☁️ Sending friend request from \(fromUserId) to \(toUserId)...")
        
        let sortedIds = [fromUserId, toUserId].sorted()
        let friendshipId = sortedIds.joined(separator: "_")
        let friendshipRef = db.collection("friendships").document(friendshipId)
        
        do {
            // Check if friendship already exists
            let snapshot = try await friendshipRef.getDocument()
            
            if snapshot.exists,
               let data = snapshot.data(),
               let status = data["status"] as? String,
               let requestedBy = data["requestedBy"] as? String {
                
                if status == "pending" && requestedBy != fromUserId {
                    // They already sent us a request! Auto-accept it (mutual interest)
                    print("🎉 Mutual friend request detected! Auto-accepting...")
                    try await friendshipRef.updateData([
                        "status": "accepted",
                        "acceptedAt": FieldValue.serverTimestamp()
                    ])
                    print("✅ Friend request auto-accepted (mutual interest)")
                    return
                } else if status == "accepted" {
                    print("⚠️ Already friends with this user")
                    return
                } else {
                    print("⚠️ Friend request already sent")
                    return
                }
            }
            
            // No existing friendship, create new request
            let newData: [String: Any] = [
                "userId1": sortedIds[0],
                "userId2": sortedIds[1],
                "status": "pending",
                "requestedBy": fromUserId,
                "createdAt": FieldValue.serverTimestamp()
            ]
            
            try await friendshipRef.setData(newData)
            print("✅ Friend request sent")
        } catch {
            print("❌ Failed to send friend request: \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Accept friend request
    func acceptFriendRequest(friendshipId: String) async throws {
        print("☁️ Accepting friend request \(friendshipId)...")
        
        let friendshipRef = db.collection("friendships").document(friendshipId)
        
        do {
            try await friendshipRef.updateData([
                "status": "accepted",
                "acceptedAt": FieldValue.serverTimestamp()
            ])
            print("✅ Friend request accepted")
        } catch {
            print("❌ Failed to accept friend request: \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Decline friend request
    func declineFriendRequest(friendshipId: String) async throws {
        print("☁️ Declining friend request \(friendshipId)...")
        
        do {
            try await db.collection("friendships").document(friendshipId).delete()
            print("✅ Friend request declined")
        } catch {
            print("❌ Failed to decline friend request: \(error)")
            throw FirebaseError.deleteFailed(error.localizedDescription)
        }
    }
    
    /// Fetch friends (accepted friendships)
    func fetchFriends(userId: String) async throws -> [[String: Any]] {
        
        do {
            // Query friendships where user is userId1 or userId2 and status is accepted
            let query1 = db.collection("friendships")
                .whereField("userId1", isEqualTo: userId)
                .whereField("status", isEqualTo: "accepted")
            
            let query2 = db.collection("friendships")
                .whereField("userId2", isEqualTo: userId)
                .whereField("status", isEqualTo: "accepted")
            
            let snapshot1 = try await query1.getDocuments()
            let snapshot2 = try await query2.getDocuments()
            
            let friendships = (snapshot1.documents + snapshot2.documents).map { doc in
                var data = doc.data()
                data["id"] = doc.documentID
                return data
            }
            
            print("✅ Found \(friendships.count) friends")
            return friendships
        } catch {
            print("❌ Failed to fetch friends: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch pending friend requests (incoming)
    func fetchPendingRequests(userId: String) async throws -> [[String: Any]] {
        print("☁️ Fetching pending requests for user \(userId)...")
        
        do {
            // Query for requests where current user is userId1
            let query1 = db.collection("friendships")
                .whereField("userId1", isEqualTo: userId)
                .whereField("status", isEqualTo: "pending")
            
            // Query for requests where current user is userId2
            let query2 = db.collection("friendships")
                .whereField("userId2", isEqualTo: userId)
                .whereField("status", isEqualTo: "pending")
            
            let snapshot1 = try await query1.getDocuments()
            let snapshot2 = try await query2.getDocuments()
            
            var allRequests: [[String: Any]] = []
            
            // Process results from both queries
            for doc in snapshot1.documents {
                var data = doc.data()
                data["id"] = doc.documentID
                
                // Only include if someone else sent the request (not us)
                if let requestedBy = data["requestedBy"] as? String, requestedBy != userId {
                    allRequests.append(data)
                }
            }
            
            for doc in snapshot2.documents {
                var data = doc.data()
                data["id"] = doc.documentID
                
                // Only include if someone else sent the request (not us)
                if let requestedBy = data["requestedBy"] as? String, requestedBy != userId {
                    allRequests.append(data)
                }
            }
            
            print("✅ Found \(allRequests.count) pending requests")
            return allRequests
        } catch {
            print("❌ Failed to fetch pending requests: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    /// Fetch match events from Firestore (for Key Moments tab)
    func fetchMatchEvents(matchId: Int) async throws -> [MatchEvent] {
        // Fetching match events from Firebase
        
        do {
            let query = db.collection("matchEvents")
                .whereField("matchId", isEqualTo: matchId)
                .order(by: "minute")
            
            let snapshot = try await query.getDocuments()
            
            let events = snapshot.documents.compactMap { doc -> MatchEvent? in
                let data = doc.data()
                
                // Parse MatchEvent from Firestore data
                guard let matchId = data["matchId"] as? Int,
                      let minute = data["minute"] as? Int,
                      let eventTypeString = data["eventType"] as? String,
                      let eventType = BanterEventType(rawValue: eventTypeString),
                      let description = data["description"] as? String,
                      let teamId = data["teamId"] as? Int,
                      let teamName = data["teamName"] as? String,
                      let homeScore = data["homeScore"] as? Int,
                      let awayScore = data["awayScore"] as? Int else {
                    print("⚠️ Skipping event with incomplete data: \(doc.documentID)")
                    return nil
                }
                
                let player = data["player"] as? String
                let assist = data["assist"] as? String
                let detail = data["detail"] as? String
                let banterCount = data["banterCount"] as? Int ?? 0
                
                // Parse timestamp
                let timestamp: Date
                if let firestoreTimestamp = data["timestamp"] as? Timestamp {
                    timestamp = firestoreTimestamp.dateValue()
                } else {
                    timestamp = Date()
                }
                
                return MatchEvent(
                    id: doc.documentID,
                    matchId: matchId,
                    timestamp: timestamp,
                    minute: minute,
                    eventType: eventType,
                    description: description,
                    teamId: teamId,
                    teamName: teamName,
                    player: player,
                    assist: assist,
                    homeScore: homeScore,
                    awayScore: awayScore,
                    detail: detail,
                    banterCount: banterCount
                )
            }
            
            return events
            
        } catch {
            print("❌ Failed to fetch match events: \(error)")
            throw error
        }
    }
    
    /// Fetch match statistics from Firestore (for Stats tab)
    func fetchMatchStatistics(matchId: Int) async throws -> FormattedMatchStatistics {
        // Fetching match statistics from Firebase
        
        do {
            let doc = try await db.collection("matchStatistics").document("\(matchId)").getDocument()
            
            guard doc.exists, let data = doc.data() else {
                print("⚠️ No statistics found for match \(matchId)")
                throw NSError(domain: "FirebaseManager", code: 404, userInfo: [NSLocalizedDescriptionKey: "Statistics not found"])
            }
            
            // Parse team data
            guard let homeTeamData = data["homeTeam"] as? [String: Any],
                  let awayTeamData = data["awayTeam"] as? [String: Any],
                  let homeTeamName = homeTeamData["name"] as? String,
                  let awayTeamName = awayTeamData["name"] as? String,
                  let homeStatsRaw = homeTeamData["stats"] as? [String: Any],
                  let awayStatsRaw = awayTeamData["stats"] as? [String: Any] else {
                print("⚠️ Invalid statistics format for match \(matchId)")
                throw NSError(domain: "FirebaseManager", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid statistics format"])
            }
            
            // Convert stats to [String: String] format (handle numbers and nulls)
            let homeStats = convertStatsToStringDict(homeStatsRaw)
            let awayStats = convertStatsToStringDict(awayStatsRaw)
            
            let formattedStats = FormattedMatchStatistics(
                homeTeam: homeTeamName,
                awayTeam: awayTeamName,
                homeStats: homeStats,
                awayStats: awayStats
            )
            
            return formattedStats
            
        } catch {
            print("❌ Failed to fetch match statistics: \(error)")
            throw error
        }
    }
    
    /// Helper to convert raw stats (with numbers/nulls) to [String: String]
    private func convertStatsToStringDict(_ raw: [String: Any]) -> [String: String] {
        // Map Firebase keys to match the exact format expected by iOS app
        let keyMapping: [String: String] = [
            "shots_on_goal": "Shots on Goal",
            "shots_off_goal": "Shots off Goal",
            "total_shots": "Total Shots",
            "blocked_shots": "Blocked Shots",
            "shots_insidebox": "Shots insidebox",
            "shots_outsidebox": "Shots outsidebox",
            "fouls": "Fouls",
            "corner_kicks": "Corner Kicks",
            "offsides": "Offsides",
            "ball_possession": "Ball Possession",
            "yellow_cards": "Yellow Cards",
            "red_cards": "Red Cards",
            "goalkeeper_saves": "Goalkeeper Saves",
            "total_passes": "Total passes",
            "passes_accurate": "Passes accurate",
            "passes_%": "Passes %",
            "expected_goals": "Expected Goals"
        ]
        
        var result: [String: String] = [:]
        
        for (key, value) in raw {
            // Map to display key
            let displayKey = keyMapping[key] ?? key.replacingOccurrences(of: "_", with: " ").capitalized
            
            // Convert value to string
            if let stringValue = value as? String {
                result[displayKey] = stringValue
            } else if let numberValue = value as? NSNumber {
                result[displayKey] = "\(numberValue)"
            } else if value is NSNull {
                result[displayKey] = "0"
            } else {
                result[displayKey] = "\(value)"
            }
        }
        
        return result
    }
}

// MARK: - Array Extension for Batching

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0 ..< Swift.min($0 + size, count)])
        }
    }
}


