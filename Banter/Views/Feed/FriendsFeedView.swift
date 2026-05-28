//
//  FriendsFeedView.swift
//  Banter
//
//  Friends-only banter feed showing posts from your network
//

import SwiftUI

struct FriendsFeedView: View {
    @StateObject private var banterManager = BanterManager.shared
    @StateObject private var voteManager = VoteManager.shared
    @State private var banters: [BanterMoment] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedBanter: BanterMoment?
    @State private var showingDetail = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                if isLoading {
                    loadingView
                } else if let error = errorMessage {
                    errorView(error)
                } else if banters.isEmpty {
                    emptyStateView
                } else {
                    feedScrollView
                }
            }
            .navigationTitle("Friends")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await loadFeed()
            }
            .task {
                await loadFeed()
            }
            .sheet(isPresented: $showingDetail) {
                if let banter = selectedBanter {
                    BanterDetailView(banter: banter)
                }
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading friends' banter...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "person.2.slash")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            
            Text("No Friend Banters Yet")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("When your friends post banter, it will appear here. Add friends to see their posts!")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Spacer()
        }
    }
    
    // MARK: - Error View
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            
            Text("⚠️")
                .font(.system(size: 64))
            
            Text("Error")
                .font(.title2)
                .fontWeight(.bold)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button("Try Again") {
                Task {
                    await loadFeed()
                }
            }
            .buttonStyle(.bordered)
            
            Spacer()
        }
    }
    
    // MARK: - Feed Scroll View
    
    private var feedScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(banters) { banter in
                    BanterMomentCard(moment: banter, userTeamLogo: nil, username: nil)
                        .onTapGesture {
                            selectedBanter = banter
                            showingDetail = true
                        }
                }
            }
            .padding()
        }
    }
    
    // MARK: - Data Loading
    
    private func loadFeed() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Fetch all friend banters
            let allBanters = try await banterManager.fetchRecentBantersFromFriends(limit: 100)
            
            // Filter to friends-only and both visibility
            let friendBanters = allBanters.filter { banter in
                let vis = banter.visibility ?? "friendsOnly"
                return vis == "friendsOnly" || vis == "both"
            }
            
            // Sort by timestamp (most recent first)
            banters = friendBanters.sorted { $0.timestamp > $1.timestamp }
            
            // Load votes for these banters
            let banterIds = banters.map { $0.id.uuidString }
            if !banterIds.isEmpty {
                try await voteManager.fetchUserVotes(banterIds: banterIds)
                try await voteManager.fetchVoteStats(banterIds: banterIds)
            }
            
            isLoading = false
        } catch {
            print("❌ Failed to load friends feed: \(error)")
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}

#Preview {
    FriendsFeedView()
}

