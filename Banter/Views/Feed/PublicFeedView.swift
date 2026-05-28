//
//  PublicFeedView.swift
//  Banter
//
//  Public banter feed showing top-ranked posts for each game
//

import SwiftUI
import FirebaseFirestore

struct PublicFeedView: View {
    @StateObject private var voteManager = VoteManager.shared
    @State private var matchGroups: [MatchBanterPublicGroup] = []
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
                } else if matchGroups.isEmpty {
                    emptyStateView
                } else {
                    feedScrollView
                }
            }
            .navigationTitle("Public")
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
            Text("Loading trending banter...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "globe")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            
            Text("No Public Banters Yet")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Be the first to post public banter! Your best moments will appear here for everyone to see.")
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
            LazyVStack(spacing: 24) {
                ForEach(matchGroups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        // Match header
                        PublicMatchHeader(matchInfo: group.matchInfo)
                        
                        // Top banters for this match (up to 20)
                        ForEach(group.topBanters.prefix(20)) { banter in
                            BanterMomentCard(moment: banter, userTeamLogo: nil, username: nil)
                                .onTapGesture {
                                    selectedBanter = banter
                                    showingDetail = true
                                }
                        }
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
    }
    
    // MARK: - Data Loading
    
    private func loadFeed() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Fetch recent public banters
            let db = Firestore.firestore()
            
            // Query public banters from the last 7 days
            let weekAgo = Calendar.current.date(byAdding: .day, value: -7, to: Date())!
            
            let snapshot = try await db.collection("banterMoments")
                .whereField("timestamp", isGreaterThan: weekAgo)
                .whereField("visibility", in: ["public", "both", "publiconly"])
                .order(by: "timestamp", descending: true)
                .limit(to: 200)
                .getDocuments()
            
            let allBanters = snapshot.documents.compactMap { doc in
                BanterMoment(from: doc.data())
            }
            
            // Group by match
            let grouped = Dictionary(grouping: allBanters) { $0.matchId }
            
            // Create match groups with top banters
            var newMatchGroups: [MatchBanterPublicGroup] = []
            
            for (matchId, matchBanters) in grouped {
                // Sort by vote score (highest first)
                let sortedBanters = matchBanters.sorted { banter1, banter2 in
                    // Primary: vote score
                    if banter1.voteScore != banter2.voteScore {
                        return banter1.voteScore > banter2.voteScore
                    }
                    // Secondary: timestamp (more recent first)
                    return banter1.timestamp > banter2.timestamp
                }
                
                // Fetch match info (simplified - just use first banter's info)
                if let firstBanter = sortedBanters.first {
                    let matchInfo = PublicMatchInfo(
                        matchId: matchId,
                        rivalTeam: firstBanter.rivalTeam,
                        score: firstBanter.score,
                        banterCount: sortedBanters.count
                    )
                    
                    let group = MatchBanterPublicGroup(
                        matchInfo: matchInfo,
                        topBanters: sortedBanters
                    )
                    
                    newMatchGroups.append(group)
                }
            }
            
            // Sort match groups by most recent banter
            matchGroups = newMatchGroups.sorted { group1, group2 in
                guard let first1 = group1.topBanters.first,
                      let first2 = group2.topBanters.first else {
                    return false
                }
                return first1.timestamp > first2.timestamp
            }
            
            // Load votes for all banters
            let allBanterIds = allBanters.map { $0.id.uuidString }
            if !allBanterIds.isEmpty {
                try await voteManager.fetchUserVotes(banterIds: allBanterIds)
                try await voteManager.fetchVoteStats(banterIds: allBanterIds)
            }
            
            isLoading = false
        } catch {
            print("❌ Failed to load public feed: \(error)")
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
}

// MARK: - Supporting Types

struct MatchBanterPublicGroup: Identifiable {
    let id = UUID()
    let matchInfo: PublicMatchInfo
    let topBanters: [BanterMoment]
}

struct PublicMatchInfo {
    let matchId: Int
    let rivalTeam: String
    let score: String
    let banterCount: Int
}

struct PublicMatchHeader: View {
    let matchInfo: PublicMatchInfo
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(matchInfo.rivalTeam)
                    .font(.headline)
                    .fontWeight(.bold)
                
                Text("\(matchInfo.score) • \(matchInfo.banterCount) banters")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "flame.fill")
                .foregroundColor(.orange)
                .font(.title2)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}

#Preview {
    PublicFeedView()
}

