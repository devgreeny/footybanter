//
//  FriendManager.swift
//  Banter
//
//  Manages friend relationships and requests
//

import Foundation
import Combine

class FriendManager: ObservableObject {
    static let shared = FriendManager()
    
    @Published var friends: [Friend] = []
    @Published var pendingRequests: [FriendRequest] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var sentRequestUserIds: Set<String> = [] // Track sent requests
    
    private let firebaseManager = FirebaseManager.shared
    
    private init() {}
    
    // MARK: - Friend Operations
    
    /// Search for users by username
    func searchUsers(username: String) async throws -> [Friend] {
        print("🔍 Searching for users: \(username)")
        isLoading = true
        defer { isLoading = false }
        
        do {
            let usersData = try await firebaseManager.searchUsers(username: username)
            let users = usersData.compactMap { Friend(from: $0) }
            
            // Filter out current user
            let currentUserId = try? firebaseManager.requireUserId()
            let filteredUsers = users.filter { $0.id != currentUserId }
            
            print("✅ Found \(filteredUsers.count) users")
            return filteredUsers
        } catch {
            errorMessage = "Failed to search users: \(error.localizedDescription)"
            throw error
        }
    }
    
    /// Send friend request
    func sendFriendRequest(to user: Friend) async throws {
        print("📤 Sending friend request to \(user.username)")
        isLoading = true
        defer { isLoading = false }
        
        do {
            let currentUserId = try firebaseManager.requireUserId()
            try await firebaseManager.sendFriendRequest(fromUserId: currentUserId, toUserId: user.id)
            
            // Track that we sent a request to this user
            _ = await MainActor.run {
                sentRequestUserIds.insert(user.id)
            }
            
            // Refresh to get updated friendship status (in case it was auto-accepted)
            await refreshAll()
            
            print("✅ Friend request sent to \(user.username)")
        } catch {
            errorMessage = "Failed to send friend request: \(error.localizedDescription)"
            throw error
        }
    }
    
    /// Accept friend request
    func acceptFriendRequest(_ request: FriendRequest) async throws {
        print("✅ Accepting friend request from \(request.fromUser.username)")
        isLoading = true
        defer { isLoading = false }
        
        do {
            try await firebaseManager.acceptFriendRequest(friendshipId: request.id)
            
            // Update local state
            await MainActor.run {
                pendingRequests.removeAll { $0.id == request.id }
                friends.append(request.fromUser)
            }
            
            print("✅ Friend request accepted")
        } catch {
            errorMessage = "Failed to accept friend request: \(error.localizedDescription)"
            throw error
        }
    }
    
    /// Decline friend request
    func declineFriendRequest(_ request: FriendRequest) async throws {
        print("❌ Declining friend request from \(request.fromUser.username)")
        isLoading = true
        defer { isLoading = false }
        
        do {
            try await firebaseManager.declineFriendRequest(friendshipId: request.id)
            
            // Update local state
            await MainActor.run {
                pendingRequests.removeAll { $0.id == request.id }
            }
            
            print("✅ Friend request declined")
        } catch {
            errorMessage = "Failed to decline friend request: \(error.localizedDescription)"
            throw error
        }
    }
    
    /// Remove friend (unfriend)
    func removeFriend(_ friend: Friend) async throws {
        print("🗑️ Removing friend \(friend.username)")
        isLoading = true
        defer { isLoading = false }
        
        do {
            let currentUserId = try firebaseManager.requireUserId()
            let friendshipId = [currentUserId, friend.id].sorted().joined(separator: "_")
            
            try await firebaseManager.declineFriendRequest(friendshipId: friendshipId)
            
            // Update local state
            await MainActor.run {
                friends.removeAll { $0.id == friend.id }
            }
            
            print("✅ Friend removed")
        } catch {
            errorMessage = "Failed to remove friend: \(error.localizedDescription)"
            throw error
        }
    }
    
    // MARK: - Data Fetching
    
    /// Fetch friends list
    func fetchFriends() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let currentUserId = try firebaseManager.requireUserId()
            let friendshipsData = try await firebaseManager.fetchFriends(userId: currentUserId)
            
            // Extract friend user IDs
            var friendIds: [String] = []
            for friendshipData in friendshipsData {
                if let userId1 = friendshipData["userId1"] as? String,
                   let userId2 = friendshipData["userId2"] as? String {
                    let friendId = userId1 == currentUserId ? userId2 : userId1
                    friendIds.append(friendId)
                }
            }
            
            // Fetch friend profiles
            var friendsList: [Friend] = []
            for friendId in friendIds {
                if let userData = try await firebaseManager.fetchUserProfile(userId: friendId),
                   let friend = Friend(from: userData) {
                    friendsList.append(friend)
                }
            }
            
            await MainActor.run {
                self.friends = friendsList.sorted { $0.username < $1.username }
            }
            
            print("✅ Fetched \(friendsList.count) friends")
        } catch {
            errorMessage = "Failed to fetch friends: \(error.localizedDescription)"
            print("❌ Error fetching friends: \(error)")
        }
    }
    
    /// Fetch pending friend requests
    func fetchPendingRequests() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            let currentUserId = try firebaseManager.requireUserId()
            let requestsData = try await firebaseManager.fetchPendingRequests(userId: currentUserId)
            
            // Build friend requests with sender info
            var requests: [FriendRequest] = []
            for requestData in requestsData {
                if let friendshipId = requestData["id"] as? String,
                   let requestedBy = requestData["requestedBy"] as? String,
                   let userData = try await firebaseManager.fetchUserProfile(userId: requestedBy),
                   let fromUser = Friend(from: userData) {
                    
                    let request = FriendRequest(
                        id: friendshipId,
                        fromUser: fromUser,
                        toUserId: currentUserId,
                        status: .pending,
                        createdAt: requestData["createdAt"] as? Date
                    )
                    requests.append(request)
                }
            }
            
            await MainActor.run {
                self.pendingRequests = requests.sorted { ($0.createdAt ?? Date()) > ($1.createdAt ?? Date()) }
            }
            
            print("✅ Fetched \(requests.count) pending requests")
        } catch {
            errorMessage = "Failed to fetch pending requests: \(error.localizedDescription)"
            print("❌ Error fetching pending requests: \(error)")
        }
    }
    
    /// Get friend IDs (for querying moments)
    func getFriendIds() -> [String] {
        return friends.map { $0.id }
    }
    
    /// Check if user is a friend
    func isFriend(userId: String) -> Bool {
        return friends.contains { $0.id == userId }
    }
    
    /// Refresh all friend data
    func refreshAll() async {
        await fetchFriends()
        await fetchPendingRequests()
    }
}



