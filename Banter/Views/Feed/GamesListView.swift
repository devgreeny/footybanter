//
//  GamesListView.swift
//  Banter
//
//  Game-centric banter feed - shows games with banter activity
//

import SwiftUI
import FirebaseFirestore
import Combine

struct GamesListView: View {
    @StateObject private var viewModel = GamesListViewModel()
    @StateObject private var liveMonitor = LiveMatchMonitor.shared
    @StateObject private var deepLinkManager = DeepLinkManager.shared
    
    // For programmatic navigation via deep link
    @State private var deepLinkGame: GameWithBanters?
    @State private var navigateToDeepLink = false
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                if viewModel.isLoading {
                    loadingView
                } else if let error = viewModel.errorMessage {
                    errorView(error)
                } else if viewModel.gamesWithBanters.isEmpty {
                    emptyStateView
                } else {
                    gamesScrollView
                }
                
                // Hidden NavigationLink for programmatic deep link navigation
                if let game = deepLinkGame {
                    NavigationLink(
                        destination: GameBanterDetailView(game: game),
                        isActive: $navigateToDeepLink,
                        label: { EmptyView() }
                    )
                    .hidden()
                }
            }
            .navigationTitle("Banter")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await viewModel.loadGames()
            }
        }
        .task {
            await viewModel.loadGames()
            liveMonitor.startMonitoring()
            
            // Check for pending deep link on appear
            if let matchId = deepLinkManager.targetMatchId {
                print("🔗 GamesListView appeared with pending deep link: \(matchId)")
                handleDeepLink(matchId: matchId)
            }
        }
        .onDisappear {
            liveMonitor.stopMonitoring()
        }
        .onChange(of: liveMonitor.refreshCounter) { _, _ in
            viewModel.updateLiveData(from: liveMonitor.liveMatches)
        }
        .onChange(of: deepLinkManager.targetMatchId) { _, matchId in
            // Handle deep link navigation to a specific game
            guard let matchId = matchId else { return }
            handleDeepLink(matchId: matchId)
        }
    }
    
    /// Handle deep link navigation to a specific match
    private func handleDeepLink(matchId: Int) {
        print("🔗 GamesListView: Handling deep link to match \(matchId)")
        print("🔗 GamesListView: Current games count: \(viewModel.gamesWithBanters.count)")
        
        // First check if the game is already in our list
        if let game = viewModel.gamesWithBanters.first(where: { $0.id == matchId }) {
            print("🔗 GamesListView: Found game in list, navigating...")
            deepLinkGame = game
            // Small delay to let SwiftUI render the NavigationLink
            Task {
                try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                await MainActor.run {
                    navigateToDeepLink = true
                    deepLinkManager.clearPendingNavigation()
                }
            }
            return
        }
        
        print("🔗 GamesListView: Game not in list, fetching from Firebase...")
        
        // If not in list, fetch the match and create a GameWithBanters
        Task {
            do {
                print("🔗 GamesListView: Fetching match \(matchId)...")
                let match = try await FirebaseMatchService.shared.fetchMatchById(matchId)
                if let match = match {
                    print("🔗 GamesListView: Match fetched! \(match.teams.home.name) vs \(match.teams.away.name)")
                    let game = GameWithBanters(id: matchId, match: match, banters: [])
                    await MainActor.run {
                        deepLinkGame = game
                        print("🔗 GamesListView: deepLinkGame set, waiting for NavigationLink to render...")
                    }
                    // Small delay to let SwiftUI render the NavigationLink
                    try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
                    await MainActor.run {
                        navigateToDeepLink = true
                        print("🔗 GamesListView: navigateToDeepLink = true, should navigate now!")
                        deepLinkManager.clearPendingNavigation()
                    }
                } else {
                    print("❌ GamesListView: Match not found in Firebase")
                    deepLinkManager.clearPendingNavigation()
                }
            } catch {
                print("❌ GamesListView: Failed to fetch match: \(error)")
                deepLinkManager.clearPendingNavigation()
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading games...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Error View
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 64))
                .foregroundColor(.orange)
            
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
                    await viewModel.loadGames()
                }
            }
            .buttonStyle(.bordered)
            
            Spacer()
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "sportscourt")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            
            Text("No Upcoming Games")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Add your team and rivals in settings to see upcoming matches here.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Spacer()
        }
    }
    
    // MARK: - Games Scroll View
    
    private var gamesScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(viewModel.sortedGames) { game in
                    NavigationLink(destination: GameBanterDetailView(game: game)) {
                        GameBanterCard(game: game, friendUserIds: viewModel.friendUserIds)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }
}

// MARK: - Game Banter Card

struct GameBanterCard: View {
    let game: GameWithBanters
    let friendUserIds: Set<String>
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    private var hasFriendBanters: Bool {
        game.banters.contains { banter in
            guard let posterId = banter.userId else { return false }
            return friendUserIds.contains(posterId) || posterId == currentUserId
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Status badge row
            HStack {
                // Live/Status badge
                statusBadge
                
                Spacer()
                
                // Friend indicator
                if hasFriendBanters {
                    HStack(spacing: 4) {
                        Image(systemName: "person.2.fill")
                            .font(.caption2)
                        Text("Friends")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.15))
                    .cornerRadius(8)
                }
            }
            
            // Teams and score row
            HStack(spacing: 0) {
                // Home team
                VStack(spacing: 6) {
                    TeamLogo(logoURL: game.match.teams.home.logo, size: 48)
                    Text(game.match.teams.home.name)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
                
                // Score
                VStack(spacing: 4) {
                    if game.match.fixture.status.isPending {
                        Text("vs")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.secondary)
                    } else {
                        Text(game.scoreString)
                            .font(.system(size: 28, weight: .bold))
                    }
                    
                    if game.match.fixture.status.isLive {
                        Text(game.match.displayMinute)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.red)
                    }
                }
                .frame(width: 80)
                
                // Away team
                VStack(spacing: 6) {
                    TeamLogo(logoURL: game.match.teams.away.logo, size: 48)
                    Text(game.match.teams.away.name)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)
            }
            
            Divider()
            
            // Banter activity row
            HStack {
                // Banter count
                HStack(spacing: 6) {
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                    
                    Text("\(game.totalBanters) banter\(game.totalBanters == 1 ? "" : "s")")
                        .font(.subheadline)
                        .fontWeight(.medium)
                }
                
                if game.momentCount > 0 {
                    Text("·")
                        .foregroundColor(.secondary)
                    
                    Text("\(game.momentCount) moment\(game.momentCount == 1 ? "" : "s")")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Arrow
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
    }
    
    @ViewBuilder
    private var statusBadge: some View {
        if game.match.fixture.status.isLive {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 8, height: 8)
                Text("LIVE")
                    .font(.caption2)
                    .fontWeight(.bold)
            }
            .foregroundColor(.red)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.red.opacity(0.15))
            .cornerRadius(8)
        } else if game.match.fixture.status.isFinished {
            Text("FT")
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.gray)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(8)
        } else {
            // Upcoming - show kickoff time
            Text(game.statusDisplay)
                .font(.caption2)
                .fontWeight(.bold)
                .foregroundColor(.blue)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.blue.opacity(0.15))
                .cornerRadius(8)
        }
    }
}

// MARK: - ViewModel

@MainActor
class GamesListViewModel: ObservableObject {
    @Published var gamesWithBanters: [GameWithBanters] = []
    @Published var isLoading = true
    @Published var errorMessage: String?
    @Published var friendUserIds: Set<String> = []
    
    private let db = Firestore.firestore()
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    // Sorted games (friend/own banters first, then by banter count, then by recency)
    var sortedGames: [GameWithBanters] {
        gamesWithBanters.sorted { game1, game2 in
            // Priority 1: Games with friend or own banters
            let hasFriend1 = game1.banters.contains { banter in
                let posterId = banter.userId ?? ""
                return friendUserIds.contains(posterId) || posterId == currentUserId
            }
            let hasFriend2 = game2.banters.contains { banter in
                let posterId = banter.userId ?? ""
                return friendUserIds.contains(posterId) || posterId == currentUserId
            }
            
            if hasFriend1 && !hasFriend2 { return true }
            if !hasFriend1 && hasFriend2 { return false }
            
            // Priority 2: Live games
            if game1.match.fixture.status.isLive && !game2.match.fixture.status.isLive { return true }
            if !game1.match.fixture.status.isLive && game2.match.fixture.status.isLive { return false }
            
            // Priority 3: Banter count (more banters = higher)
            if game1.totalBanters != game2.totalBanters {
                return game1.totalBanters > game2.totalBanters
            }

            // Priority 4: Upcoming kickoff time (when both have 0 banters)
            if game1.totalBanters == 0 && game2.totalBanters == 0 {
                return game1.match.timestamp < game2.match.timestamp
            }
            
            // Priority 5: Most recent banter
            let time1 = game1.lastBanterTime ?? Date.distantPast
            let time2 = game2.lastBanterTime ?? Date.distantPast
            return time1 > time2
        }
    }
    
    func loadGames() async {
        isLoading = true
        errorMessage = nil
        
        do {
            // Load friend IDs for sorting
            await loadFriendIds()
            
            // 1) Build the set of relevant team IDs (user's main team + friends' teams)
            guard let userId = FirebaseManager.shared.currentUserId else { return }
            var relevantTeamIds = Set<Int>()
            
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                relevantTeamIds.insert(profile.mainTeam.id)
            }
            
            // Get friends' teams
            let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
            let friendIds = friendships.compactMap { friendship -> String? in
                let uId1 = friendship["userId1"] as? String
                let uId2 = friendship["userId2"] as? String
                return uId1 == userId ? uId2 : uId1
            }
            
            for friendId in friendIds {
                if let friendProfile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: friendId) {
                    relevantTeamIds.insert(friendProfile.mainTeam.id)
                }
            }
            
            // 2) Get recent banters (last 24 hours)
            let now = Date()
            let yesterday = now.addingTimeInterval(-24 * 60 * 60)
            
            let bantersSnapshot = try await db.collection("banterMoments")
                .whereField("timestamp", isGreaterThan: yesterday)
                .order(by: "timestamp", descending: true)
                .limit(to: 500)
                .getDocuments()
            
            let allBanters = bantersSnapshot.documents.compactMap { doc in
                BanterMoment(from: doc.data())
            }
            
            // Group banters by matchId
            let bantersByMatch = Dictionary(grouping: allBanters) { $0.matchId }
            
            // Fetch match data for each unique match
            let matchIds = Array(bantersByMatch.keys)
            var gamesDict: [Int: GameWithBanters] = [:]
            
            // Fetch matches in batches - ONLY add if they involve relevant teams
            for chunk in matchIds.chunked(into: 10) {
                let matchesSnapshot = try await db.collection("matches")
                    .whereField("fixtureId", in: chunk)
                    .getDocuments()
                
                for doc in matchesSnapshot.documents {
                    if let match = FirebaseMatchService.shared.parseMatchFromDocument(doc.data()) {
                        // FILTER: Only add if home or away team is relevant
                        if relevantTeamIds.contains(match.teams.home.id) || relevantTeamIds.contains(match.teams.away.id) {
                            let matchBanters = bantersByMatch[match.id] ?? []
                            gamesDict[match.id] = GameWithBanters(
                                id: match.id,
                                match: match,
                                banters: matchBanters
                            )
                        }
                    }
                }
            }
            
            // 3) Add live matches - ONLY if they involve relevant teams
            let liveMatches = LiveMatchMonitor.shared.liveMatches
            for liveMatch in liveMatches {
                if relevantTeamIds.contains(liveMatch.teams.home.id) || relevantTeamIds.contains(liveMatch.teams.away.id) {
                    if gamesDict[liveMatch.id] == nil {
                        gamesDict[liveMatch.id] = GameWithBanters(
                            id: liveMatch.id,
                            match: liveMatch,
                            banters: []
                        )
                    }
                }
            }

            // 4) Load relevant upcoming games
            let upcomingRelevantGames = try await loadRelevantUpcomingGames(limit: 10)
            for game in upcomingRelevantGames {
                if gamesDict[game.id] == nil {
                    gamesDict[game.id] = game
                }
            }
            
            gamesWithBanters = Array(gamesDict.values)
            isLoading = false
            
        } catch {
            print("❌ Failed to load games: \(error)")
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    /// Load upcoming fixtures for teams relevant to the user
    /// NEW LOGIC: Only show games where your main team plays OR a friend's team plays
    /// Liked/hated teams no longer matter for the Banter tab
    private func loadRelevantUpcomingGames(limit: Int) async throws -> [GameWithBanters] {
        guard let userId = FirebaseManager.shared.currentUserId else { return [] }
        
        // 1) Build the set of relevant team IDs
        var relevantTeamIds = Set<Int>()
        var userMainTeamId: Int? = nil
        
        // User profile: ONLY main team (not liked/hated)
        if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
            userMainTeamId = profile.mainTeam.id
            relevantTeamIds.insert(profile.mainTeam.id)
        }
        
        // Friends: their main team IDs
        let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
        let friendIds = friendships.compactMap { friendship -> String? in
            let userId1 = friendship["userId1"] as? String
            let userId2 = friendship["userId2"] as? String
            return userId1 == userId ? userId2 : userId1
        }
        
        // Track friend team IDs separately
        var friendTeamIds = Set<Int>()
        for friendId in friendIds {
            if let friendProfile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: friendId) {
                friendTeamIds.insert(friendProfile.mainTeam.id)
                relevantTeamIds.insert(friendProfile.mainTeam.id)
            }
        }
        
        // If no friends, only show user's main team games
        guard !relevantTeamIds.isEmpty else { return [] }
        
        // 2) Fetch a wider upcoming window so midweek gaps still show something
        let upcomingMatches = try await FirebaseMatchService.shared.fetchUpcomingFixtures(days: 30)
        let pending = upcomingMatches.filter { $0.fixture.status.isPending }
        
        // 3) Pick the next match per team (then dedupe matches shared by 2 relevant teams)
        var nextMatchPerTeam: [Int: Match] = [:]
        for teamId in relevantTeamIds {
            if let next = pending
                .filter({ $0.teams.home.id == teamId || $0.teams.away.id == teamId })
                .sorted(by: { $0.timestamp < $1.timestamp })
                .first {
                nextMatchPerTeam[teamId] = next
            }
        }
        
        // Deduplicate by fixture id
        var uniqueByMatchId: [Int: Match] = [:]
        for match in nextMatchPerTeam.values {
            uniqueByMatchId[match.id] = match
        }
        
        let uniqueSorted = uniqueByMatchId.values.sorted { $0.timestamp < $1.timestamp }
        let limited = Array(uniqueSorted.prefix(limit))
        
        return limited.map { match in
            GameWithBanters(id: match.id, match: match, banters: [])
        }
    }
    
    private func loadFriendIds() async {
        guard let userId = FirebaseManager.shared.currentUserId else { return }
        
        do {
            let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
            let ids = friendships.compactMap { friendship -> String? in
                let userId1 = friendship["userId1"] as? String
                let userId2 = friendship["userId2"] as? String
                return userId1 == userId ? userId2 : userId1
            }
            friendUserIds = Set(ids)
        } catch {
            print("❌ Failed to load friends: \(error)")
        }
    }
    
    func updateLiveData(from liveMatches: [Match]) {
        let liveMatchDict = Dictionary(uniqueKeysWithValues: liveMatches.map { ($0.id, $0) })
        
        gamesWithBanters = gamesWithBanters.map { game in
            if let liveMatch = liveMatchDict[game.id] {
                // Update with live match data
                return GameWithBanters(
                    id: game.id,
                    match: liveMatch,
                    banters: game.banters
                )
            }
            return game
        }
    }
}

#Preview {
    GamesListView()
}

