//
//  FriendListView.swift
//  Banter
//
//  Main friends list view with search and pending requests
//

import SwiftUI

struct FriendListView: View {
    @StateObject private var friendManager = FriendManager.shared
    @State private var searchText = ""
    @State private var searchResults: [Friend] = []
    @State private var isSearching = false
    @State private var selectedFriend: Friend?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Search Bar
                searchBar
                
                ScrollView {
                    VStack(spacing: 16) {
                        // Pending Requests Section
                        if !friendManager.pendingRequests.isEmpty {
                            pendingRequestsSection
                        }
                        
                        // Search Results
                        if isSearching && !searchText.isEmpty {
                            searchResultsSection
                        }
                        
                        // Friends List
                        if !isSearching {
                            friendsListSection
                        }
                    }
                    .padding()
                }
                .refreshable {
                    await friendManager.refreshAll()
                }
            }
            .navigationTitle("Friends")
            .navigationBarTitleDisplayMode(.large)
            .sheet(item: $selectedFriend) { friend in
                UserProfileView(friend: friend)
            }
            .task {
                await friendManager.refreshAll()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                Task {
                    await friendManager.refreshAll()
                }
            }
        }
    }
    
    // MARK: - Search Bar
    
    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            
            TextField("Search username...", text: $searchText)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .onChange(of: searchText) { oldValue, newValue in
                    Task {
                        await performSearch(newValue)
                    }
                }
            
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchResults = []
                    isSearching = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
        .padding()
    }
    
    // MARK: - Pending Requests Section
    
    private var pendingRequestsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Pending Requests")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(friendManager.pendingRequests.count)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.orange)
                    .cornerRadius(12)
            }
            
            ForEach(friendManager.pendingRequests) { request in
                FriendRequestCard(request: request, friendManager: friendManager)
            }
        }
    }
    
    // MARK: - Search Results Section
    
    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Search Results")
                .font(.headline)
                .fontWeight(.bold)
            
            if friendManager.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            } else if searchResults.isEmpty {
                Text("No users found")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding()
            } else {
                ForEach(searchResults) { user in
                    SearchResultCard(user: user, friendManager: friendManager)
                }
            }
        }
    }
    
    // MARK: - Friends List Section
    
    private var friendsListSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My Friends")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                if !friendManager.friends.isEmpty {
                    Text("\(friendManager.friends.count)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            
            if friendManager.friends.isEmpty {
                emptyFriendsView
            } else {
                ForEach(friendManager.friends) { friend in
                    Button {
                        selectedFriend = friend
                    } label: {
                        FriendCard(friend: friend)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }
    
    // MARK: - Empty State
    
    private var emptyFriendsView: some View {
        VStack(spacing: 16) {
            Image(systemName: "person.2")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("No Friends Yet")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("Search for friends above to get started!")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    // MARK: - Search Logic
    
    private func performSearch(_ query: String) async {
        guard !query.isEmpty, query.count >= 2 else {
            isSearching = false
            searchResults = []
            return
        }
        
        isSearching = true
        
        do {
            let results = try await friendManager.searchUsers(username: query)
            await MainActor.run {
                searchResults = results
            }
        } catch {
            print("Search error: \(error)")
        }
    }
}

// MARK: - Friend Card

struct FriendCard: View {
    let friend: Friend
    
    var body: some View {
        HStack(spacing: 12) {
            // Team Badge (placeholder)
            ZStack {
                Circle()
                    .fill(Color.purple.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Text(friend.selectedTeamName.prefix(2))
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.purple)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(friend.username)
                    .font(.body)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text(friend.selectedTeamName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Friend Request Card

struct FriendRequestCard: View {
    let request: FriendRequest
    @ObservedObject var friendManager: FriendManager
    
    var body: some View {
        HStack(spacing: 12) {
            // Team Badge
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Text(request.fromUser.selectedTeamName.prefix(2))
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.orange)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(request.fromUser.username)
                    .font(.body)
                    .fontWeight(.semibold)
                
                Text(request.fromUser.selectedTeamName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Button {
                    Task {
                        try? await friendManager.acceptFriendRequest(request)
                    }
                } label: {
                    Image(systemName: "checkmark")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.green)
                        .cornerRadius(8)
                }
                
                Button {
                    Task {
                        try? await friendManager.declineFriendRequest(request)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.red)
                        .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color.orange.opacity(0.1))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }
}

// MARK: - Search Result Card

struct SearchResultCard: View {
    let user: Friend
    @ObservedObject var friendManager: FriendManager
    
    private var isAlreadyFriend: Bool {
        friendManager.friends.contains(where: { $0.id == user.id })
    }
    
    private var hasPendingRequest: Bool {
        // Check if we've sent them a request or they've sent us one
        friendManager.pendingRequests.contains(where: { $0.fromUser.id == user.id })
    }
    
    private var requestSent: Bool {
        // Check if we've sent a request to this user
        friendManager.sentRequestUserIds.contains(user.id)
    }
    
    var body: some View {
        let _ = print("🔵 [DEBUG] SearchResultCard rendering for \(user.username) - requestSent: \(requestSent), isAlreadyFriend: \(isAlreadyFriend), hasPendingRequest: \(hasPendingRequest)")
        
        HStack(spacing: 12) {
            // Team Badge
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 50, height: 50)
                
                Text(user.selectedTeamName.prefix(2))
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.blue)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(user.username)
                    .font(.body)
                    .fontWeight(.semibold)
                
                Text(user.selectedTeamName)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            if isAlreadyFriend {
                Text("Friends")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(8)
            } else if hasPendingRequest {
                Text("Pending")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.orange)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(8)
            } else if requestSent {
                Text("Sent")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemGray5))
                    .cornerRadius(8)
            } else {
                Button {
                    print("🔵 [DEBUG] Add button tapped for user: \(user.username)")
                    Task {
                        do {
                            print("🔵 [DEBUG] Starting friend request...")
                            try await friendManager.sendFriendRequest(to: user)
                            print("🔵 [DEBUG] Friend request completed!")
                        } catch {
                            print("❌ Failed to send friend request: \(error)")
                        }
                    }
                } label: {
                    Text("Add")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.blue)
                        .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

#Preview {
    FriendListView()
}



