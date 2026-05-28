//
//  UnifiedBanterFeedView.swift
//  Banter
//
//  Unified banter feed with Friends/Public toggle
//

import SwiftUI
import FirebaseFirestore

enum BanterFeedType: String, CaseIterable {
    case friends = "Friends Banters"
    case publicFeed = "Public Banters"
}

struct UnifiedBanterFeedView: View {
    @State private var selectedFeed: BanterFeedType = .friends
    @State private var showingCamera = false
    @State private var selectedMatch: Match?
    @State private var isLoadingMatch = false
    @State private var pendingMatchId: Int?
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Segmented control
                Picker("Feed Type", selection: $selectedFeed) {
                    ForEach(BanterFeedType.allCases, id: \.self) { feedType in
                        Text(feedType.rawValue).tag(feedType)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                
                // Feed content
                switch selectedFeed {
                case .friends:
                    FriendsFeedContent()
                case .publicFeed:
                    PublicFeedContent()
                }
            }
            .navigationTitle("Banter")
            .navigationBarTitleDisplayMode(.large)
            .overlay {
                // Loading overlay while fetching match
                if isLoadingMatch {
                    ZStack {
                        Color.black.opacity(0.5)
                            .ignoresSafeArea()
                        
                        VStack(spacing: 16) {
                            ProgressView()
                                .scaleEffect(1.5)
                                .tint(.white)
                            Text("Opening camera...")
                                .font(.headline)
                                .foregroundColor(.white)
                        }
                        .padding(30)
                        .background(Color(.systemGray5).opacity(0.9))
                        .cornerRadius(16)
                    }
                }
            }
        }
        .sheet(isPresented: $showingCamera, onDismiss: {
            // Clear state when sheet is dismissed
            selectedMatch = nil
            pendingMatchId = nil
        }) {
            if let match = selectedMatch {
                BanterCameraView(
                    matchEvent: nil,
                    match: match,
                    targetFriendNames: []
                )
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("OpenCameraForMatch"))) { notification in
            if let matchId = notification.userInfo?["matchId"] as? Int {
                // Don't start another fetch if we're already loading
                guard !isLoadingMatch else { return }
                
                pendingMatchId = matchId
                Task {
                    await openCameraForMatch(matchId: matchId)
                }
            }
        }
    }
    
    private func openCameraForMatch(matchId: Int) async {
        await MainActor.run {
            isLoadingMatch = true
        }
        
        // Fetch the match data
        do {
            let db = Firestore.firestore()
            let doc = try await db.collection("matches")
                .whereField("fixtureId", isEqualTo: matchId)
                .limit(to: 1)
                .getDocuments()
                .documents.first
            
            if let doc = doc,
               let match = FirebaseMatchService.shared.parseMatchFromDocument(doc.data()) {
                await MainActor.run {
                    isLoadingMatch = false
                    selectedMatch = match
                    // Small delay to ensure state is set before showing sheet
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        showingCamera = true
                    }
                }
            } else {
                await MainActor.run {
                    isLoadingMatch = false
                    print("❌ Match not found in Firestore for ID: \(matchId)")
                }
            }
        } catch {
            await MainActor.run {
                isLoadingMatch = false
            }
            print("❌ Failed to fetch match: \(error)")
        }
    }
}

// MARK: - Friends Feed Content (Grouped by Match + Moment)

struct FriendsFeedContent: View {
    @StateObject private var banterManager = BanterManager.shared
    @StateObject private var voteManager = VoteManager.shared
    @StateObject private var liveMatchMonitor = LiveMatchMonitor.shared
    @State private var momentGroups: [MomentGroup] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var userTeamLogos: [String: String] = [:]  // userId -> team logo URL
    @State private var userUsernames: [String: String] = [:]  // userId -> username
    @State private var cachedMatches: [Int: Match] = [:]  // Cache matches for live updates
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
            
            if isLoading {
                loadingView
            } else if let error = errorMessage {
                errorView(error)
            } else if momentGroups.isEmpty {
                emptyStateView
            } else {
                feedScrollView
            }
        }
        .refreshable {
            await loadFeed()
        }
        .task {
            await loadFeed()
            liveMatchMonitor.startMonitoring()
        }
        .onDisappear {
            liveMatchMonitor.stopMonitoring()
        }
        .onChange(of: liveMatchMonitor.refreshCounter) { _, _ in
            // Live match data updated - refresh displayed scores
            updateLiveMatchData()
        }
    }
    
    /// Update moment groups with live match data
    private func updateLiveMatchData() {
        let liveMatches = liveMatchMonitor.liveMatches
        let liveMatchDict = Dictionary(uniqueKeysWithValues: liveMatches.map { ($0.id, $0) })
        
        // Update each moment group with live data
        momentGroups = momentGroups.map { group in
            var updatedGroup = group
            
            // Check if this match is currently live
            if let liveMatch = liveMatchDict[group.matchId] {
                // Update with live data
                if liveMatch.fixture.status.isLive {
                    updatedGroup.matchStatus = liveMatch.fixture.status.short == "HT" ? .halftime : .live
                } else if liveMatch.fixture.status.isFinished {
                    updatedGroup.matchStatus = .finished
                } else if liveMatch.fixture.status.isPending {
                    updatedGroup.matchStatus = .upcoming
                }
                
                // Update live score and minute
                let homeScore = liveMatch.goals.home ?? 0
                let awayScore = liveMatch.goals.away ?? 0
                updatedGroup.liveScore = "\(homeScore)-\(awayScore)"
                updatedGroup.liveMinute = liveMatch.displayMinute
            } else if let cachedMatch = cachedMatches[group.matchId] {
                // Use cached match data
                if cachedMatch.fixture.status.isLive {
                    updatedGroup.matchStatus = cachedMatch.fixture.status.short == "HT" ? .halftime : .live
                } else if cachedMatch.fixture.status.isFinished {
                    updatedGroup.matchStatus = .finished
                } else if cachedMatch.fixture.status.isPending {
                    updatedGroup.matchStatus = .upcoming
                }
                
                let homeScore = cachedMatch.goals.home ?? 0
                let awayScore = cachedMatch.goals.away ?? 0
                updatedGroup.liveScore = "\(homeScore)-\(awayScore)"
                updatedGroup.liveMinute = cachedMatch.displayMinute
            }
            
            return updatedGroup
        }
        
        // Re-sort with live matches first
        sortMomentGroups()
    }
    
    /// Sort moment groups: Live first, then upcoming, then past
    private func sortMomentGroups() {
        momentGroups.sort { group1, group2 in
            // Priority: Live > Upcoming > Past
            let priority1 = sortPriority(for: group1)
            let priority2 = sortPriority(for: group2)
            
            if priority1 != priority2 {
                return priority1 < priority2
            }
            
            // Within same priority, sort by time
            if group1.matchStatus.isLive && group2.matchStatus.isLive {
                // Both live - sort by minute (higher minute = more recent)
                return group1.minute > group2.minute
            } else if group1.matchStatus.isPending && group2.matchStatus.isPending {
                // Both upcoming - sort by match time (earliest first)
                return group1.matchTimestamp < group2.matchTimestamp
            } else {
                // Both past - sort by banter time (most recent first)
                return group1.timestamp > group2.timestamp
            }
        }
    }
    
    /// Returns sort priority (lower = higher priority)
    private func sortPriority(for group: MomentGroup) -> Int {
        if group.matchStatus.isLive { return 0 }
        if group.matchStatus.isPending { return 1 }
        return 2 // Finished/past
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading friends' banter...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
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
    
    private var feedScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                ForEach(momentGroups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        // Moment header with match info
                        MomentHeaderWithData(group: group)
                            .padding(.horizontal, 16)
                        
                        // Carousel of banters for this moment (now includes @username above each photo)
                        BanterMomentCarousel(
                            banters: group.banters, 
                            userTeamLogos: userTeamLogos,
                            userUsernames: userUsernames,
                            matchId: group.matchId,
                            matchTimestamp: group.matchTimestamp,
                            hasPostedBanters: group.hasPostedBanters,
                            homeTeamLogo: group.homeTeamLogo,
                            awayTeamLogo: group.awayTeamLogo,
                            onDelete: {
                                // Refresh feed after deletion
                                Task {
                                    await loadFeed()
                                }
                            }
                        )
                        .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.vertical)
        }
    }
    
    private func loadFeed() async {
        isLoading = true
        errorMessage = nil
        
        do {
            guard let userId = FirebaseManager.shared.currentUserId else { return }
            
            // Step 1: Get user's team and hated teams from Firebase profile
            let userProfile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId)
            
            // Fetch friends to get their team IDs
            let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
            let friendIds = friendships.compactMap { friendship -> String? in
                let userId1 = friendship["userId1"] as? String
                let userId2 = friendship["userId2"] as? String
                return userId1 == userId ? userId2 : userId1
            }
            
            var relevantTeamIds = Set<Int>()
            
            // Add user's main team from Firebase profile (NOT liked/hated teams)
            if let userProfile = userProfile {
                relevantTeamIds.insert(userProfile.mainTeam.id)
            }
            
            // Fetch friend profiles to get their teams
            for friendId in friendIds {
                if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: friendId) {
                    relevantTeamIds.insert(profile.mainTeam.id)
                }
            }
            
            
            // Step 2: Fetch all friend banters
            let allBanters = try await banterManager.fetchRecentBantersFromFriends(limit: 100)
            
            // Filter for friends-only or both visibility
            let friendBanters = allBanters.filter { banter in
                let vis = banter.visibility ?? "friendsonly"
                return vis == "friendsonly" || vis == "both"
            }
            
            // Fetch all unique match IDs
            let uniqueMatchIds = Set(friendBanters.map { $0.matchId })
            let matches = try await fetchMatches(matchIds: Array(uniqueMatchIds))
            let matchDict = Dictionary(uniqueKeysWithValues: matches.map { ($0.id, $0) })
            
            // Step 3: Filter out banters older than 24 hours after match end
            let now = Date()
            let filteredBanters = friendBanters.filter { banter in
                guard let match = matchDict[banter.matchId] else { return true }
                
                // If match is finished, check if it ended more than 24 hours ago
                if match.fixture.status.isFinished {
                    let matchEndTime = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
                    let twentyFourHoursLater = matchEndTime.addingTimeInterval(24 * 60 * 60)
                    return now < twentyFourHoursLater
                }
                
                return true  // Keep banters from non-finished matches
            }
            
            // Step 4: Fetch upcoming matches for pre-match moments
            let upcomingMatches = try await FirebaseMatchService.shared.fetchUpcomingFixtures(days: 7)
            
            // Also get match IDs where friends have already posted pre-match banters
            let friendPreMatchIds = Set(filteredBanters.filter { $0.minute == 0 }.map { $0.matchId })
            
            // For each relevant team, get only their NEXT upcoming match
            var nextMatchPerTeam: [Int: Match] = [:]
            
            for teamId in relevantTeamIds {
                if let nextMatch = upcomingMatches
                    .filter({ $0.fixture.status.isPending && (
                        $0.teams.home.id == teamId || 
                        $0.teams.away.id == teamId
                    )})
                    .sorted(by: { $0.timestamp < $1.timestamp })
                    .first {
                    nextMatchPerTeam[teamId] = nextMatch
                }
            }
            
            // Get unique matches (dedupe if both teams are relevant)
            var relevantMatchIds = Set(nextMatchPerTeam.values.map { $0.id })
            
            // Also include games where friends have posted
            relevantMatchIds.formUnion(friendPreMatchIds)
            
            let relevantUpcomingMatches = upcomingMatches.filter { match in
                match.fixture.status.isPending && relevantMatchIds.contains(match.id)
            }
            
            // Group by match + moment (matchId + minute + eventType)
            let grouped = Dictionary(grouping: filteredBanters) { banter -> String in
                let eventType = banter.eventType?.rawValue ?? getMomentType(minute: banter.minute, score: banter.score)
                return "\(banter.matchId)_\(banter.minute)_\(eventType)"
            }
            
            var newMomentGroups: [MomentGroup] = []
            
            // Cache matches for live updates
            cachedMatches = matchDict
            
            // Add existing banter groups
            for (_, matchBanters) in grouped {
                let sortedBanters = matchBanters.sorted { $0.voteScore > $1.voteScore }
                
                if let firstBanter = sortedBanters.first,
                   let match = matchDict[firstBanter.matchId] {
                    
                    let momentType = determineMomentType(banter: firstBanter)
                    let friendNames = firstBanter.targetFriendNames?.joined(separator: ", ")
                    
                    // Determine match status
                    let matchStatus: FeedMatchStatus
                    if match.fixture.status.isLive {
                        matchStatus = match.fixture.status.short == "HT" ? .halftime : .live
                    } else if match.fixture.status.isFinished {
                        matchStatus = .finished
                    } else if match.fixture.status.isPending {
                        matchStatus = .upcoming
                    } else {
                        matchStatus = .unknown
                    }
                    
                    // Get current/live score
                    let homeScore = match.goals.home ?? 0
                    let awayScore = match.goals.away ?? 0
                    let liveScore = "\(homeScore)-\(awayScore)"
                    
                    var group = MomentGroup(
                        id: UUID(),
                        matchId: firstBanter.matchId,
                        homeTeamName: match.teams.home.name,
                        homeTeamLogo: match.teams.home.logo,
                        awayTeamName: match.teams.away.name,
                        awayTeamLogo: match.teams.away.logo,
                        score: firstBanter.score,
                        minute: firstBanter.minute,
                        momentType: momentType,
                        timestamp: firstBanter.timestamp,
                        matchTimestamp: Date(timeIntervalSince1970: TimeInterval(match.timestamp)),
                        friendNames: friendNames,
                        banters: sortedBanters,
                        hasPostedBanters: true
                    )
                    
                    // Set live data
                    group.matchStatus = matchStatus
                    group.liveScore = liveScore
                    group.liveMinute = match.displayMinute
                    
                    newMomentGroups.append(group)
                }
            }
            
            // Add pre-match moment groups (empty or with existing banters)
            for match in relevantUpcomingMatches {
                // Check if we already have banters for this pre-match
                let existingPreMatch = newMomentGroups.first { $0.matchId == match.id && $0.minute == 0 }
                
                if existingPreMatch == nil {
                    // Create empty pre-match moment
                    var group = MomentGroup(
                        id: UUID(),
                        matchId: match.id,
                        homeTeamName: match.teams.home.name,
                        homeTeamLogo: match.teams.home.logo,
                        awayTeamName: match.teams.away.name,
                        awayTeamLogo: match.teams.away.logo,
                        score: "0-0",
                        minute: 0,
                        momentType: "Pre-Match",
                        timestamp: Date(),  // Use current time for sorting
                        matchTimestamp: Date(timeIntervalSince1970: TimeInterval(match.timestamp)),
                        friendNames: nil,
                        banters: [],
                        hasPostedBanters: false
                    )
                    
                    // Set match status
                    group.matchStatus = .upcoming
                    group.liveScore = "0-0"
                    
                    // Cache match for live updates
                    cachedMatches[match.id] = match
                    
                    newMomentGroups.append(group)
                }
            }
            
            // Step 5: Fetch user team logos and usernames from profiles
            let allUserIds = Set(filteredBanters.compactMap { $0.userId })
            var newUserTeamLogos: [String: String] = [:]
            var newUserUsernames: [String: String] = [:]
            
            for uid in allUserIds {
                if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: uid) {
                    if let teamLogo = MultiLeagueTeams.getTeamLogo(teamId: profile.mainTeam.id) {
                        newUserTeamLogos[uid] = teamLogo
                    }
                    newUserUsernames[uid] = profile.username
                }
            }
            
            userTeamLogos = newUserTeamLogos
            userUsernames = newUserUsernames
            
            // Step 6: Set moment groups and sort (Live first, then upcoming, then past)
            momentGroups = newMomentGroups
            sortMomentGroups()
            
            // Load votes
            let banterIds = filteredBanters.map { $0.id.uuidString }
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
    
    private func fetchMatches(matchIds: [Int]) async throws -> [Match] {
        let db = Firestore.firestore()
        var matches: [Match] = []
        
        // Fetch matches in chunks of 10 (Firestore limit for 'in' queries)
        for chunk in matchIds.chunked(into: 10) {
            let snapshot = try await db.collection("matches")
                .whereField("fixtureId", in: chunk)
                .getDocuments()
            
            for doc in snapshot.documents {
                if let match = FirebaseMatchService.shared.parseMatchFromDocument(doc.data()) {
                    matches.append(match)
                }
            }
        }
        
        return matches
    }
    
    private func determineMomentType(banter: BanterMoment) -> String {
        if let eventType = banter.eventType {
            switch eventType {
            case .goal: return "Goal"
            case .card: return "Red Card"
            case .finalWhistle: return "Post-Match"
            default: return "Match Event"
            }
        }
        
        // Fallback to minute-based
        return getMomentType(minute: banter.minute, score: banter.score)
    }
    
    private func getMomentType(minute: Int, score: String) -> String {
        if minute == 0 {
            return "Pre-Match"
        } else if minute >= 90 {
            return "Post-Match"
        } else {
            return "Match Event"
        }
    }
}

// MARK: - Public Feed Content (Most Popular from Today)

struct PublicFeedContent: View {
    @StateObject private var voteManager = VoteManager.shared
    @State private var banters: [BanterMoment] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    var body: some View {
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
        .refreshable {
            await loadFeed()
        }
        .task {
            await loadFeed()
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading trending banter...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "globe")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            
            Text("No Public Banters Today")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Be the first to post public banter today! Your best moments will appear here for everyone to see.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Spacer()
        }
    }
    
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
    
    private var feedScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(banters) { banter in
                    BanterMomentCard(moment: banter, userTeamLogo: nil, username: nil)
                        .padding(.horizontal, 16)
                }
            }
            .padding(.vertical)
        }
    }
    
    private func loadFeed() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let db = Firestore.firestore()
            
            // Get start of today (midnight)
            let calendar = Calendar.current
            let startOfToday = calendar.startOfDay(for: Date())
            
            let snapshot = try await db.collection("banterMoments")
                .whereField("timestamp", isGreaterThan: startOfToday)
                .whereField("visibility", in: ["public", "both", "publiconly"])
                .order(by: "timestamp", descending: true)
                .limit(to: 100)
                .getDocuments()
            
            let allBanters = snapshot.documents.compactMap { doc in
                BanterMoment(from: doc.data())
            }
            
            // Sort by vote score (most popular first), regardless of match
            banters = allBanters.sorted { banter1, banter2 in
                // Primary: vote score (highest first)
                if banter1.voteScore != banter2.voteScore {
                    return banter1.voteScore > banter2.voteScore
                }
                // Secondary: timestamp (most recent first)
                return banter1.timestamp > banter2.timestamp
            }
            
            // Load votes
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

enum FeedMatchStatus: String {
    case live = "LIVE"
    case halftime = "HT"
    case upcoming = "NS"
    case finished = "FT"
    case unknown = ""
    
    var isLive: Bool {
        self == .live || self == .halftime
    }
    
    var isPending: Bool {
        self == .upcoming
    }
    
    var isFinished: Bool {
        self == .finished
    }
}

struct MomentGroup: Identifiable {
    let id: UUID
    let matchId: Int
    let homeTeamName: String
    let homeTeamLogo: String?
    let awayTeamName: String
    let awayTeamLogo: String?
    let score: String
    let minute: Int
    let momentType: String
    let timestamp: Date
    let matchTimestamp: Date
    let friendNames: String?
    let banters: [BanterMoment]
    let hasPostedBanters: Bool
    
    // Live match data
    var matchStatus: FeedMatchStatus = .unknown
    var liveScore: String? = nil
    var liveMinute: String? = nil
    
    // Display score (live if available, otherwise stored)
    var displayScore: String {
        liveScore ?? score
    }
    
    // Display minute string (live if available, otherwise format stored minute)
    var displayMinuteString: String {
        liveMinute ?? (minute > 0 ? "\(minute)'" : "")
    }
}

struct MomentHeaderWithData: View {
    let group: MomentGroup
    
    var body: some View {
        VStack(spacing: 16) {
            // Live badge if match is live
            if group.matchStatus.isLive {
                HStack {
                    Text(group.matchStatus == .halftime ? "HT" : "LIVE")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(group.matchStatus == .halftime ? Color.orange : Color.red)
                        .cornerRadius(4)
                    
                    if group.matchStatus == .live, let liveMin = group.liveMinute {
                        Text(liveMin)
                            .font(.caption)
                            .foregroundColor(.red)
                            .fontWeight(.semibold)
                    }
                }
            } else if group.matchStatus.isFinished {
                Text("FT")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
            }
            
            // Top row: [Logo]   Score - Score   [Logo]
            VStack(spacing: 4) {
                HStack(spacing: 0) {
                    Spacer()
                    
                    // Home team logo
                    if let logo = group.homeTeamLogo {
                        TeamLogo(logoURL: logo, size: 40)
                    } else {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 40, height: 40)
                    }
                    
                    Spacer()
                    
                    // Score in center (use live score if available)
                    HStack(spacing: 8) {
                        Text(parseScore().home)
                            .font(.system(size: 36, weight: .bold))
                            .frame(minWidth: 30, alignment: .trailing)
                        
                        Text("-")
                            .font(.system(size: 28, weight: .medium))
                            .foregroundColor(.secondary)
                        
                        Text(parseScore().away)
                            .font(.system(size: 36, weight: .bold))
                            .frame(minWidth: 30, alignment: .leading)
                    }
                    
                    Spacer()
                    
                    // Away team logo
                    if let logo = group.awayTeamLogo {
                        TeamLogo(logoURL: logo, size: 40)
                    } else {
                        Circle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 40, height: 40)
                    }
                    
                    Spacer()
                }
                
                // Minute or match time below score (skip if live - already shown above)
                if !group.matchStatus.isLive && !group.matchStatus.isFinished {
                    if group.minute > 0 {
                        // Match in progress - show minute
                        Text("\(group.minute)'")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        // Pre-match - show date and time
                        VStack(spacing: 2) {
                            Text(group.matchTimestamp, style: .date)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Text(group.matchTimestamp, style: .time)
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                        }
                    }
                }
            }
            
            // Bottom row: Event description
            HStack(spacing: 6) {
                if let firstBanter = group.banters.first {
                    Image(systemName: iconForMoment(group.momentType))
                        .font(.subheadline)
                        .foregroundColor(colorForMoment(group.momentType))
                    
                    // Use event description if available, otherwise construct it
                    if let eventDesc = firstBanter.eventDescription {
                        Text(cleanEventDescription(eventDesc))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        // Fallback: construct description
                        Text(constructEventDescription(for: firstBanter))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    private func parseScore() -> (home: String, away: String) {
        // Use displayScore which prefers live score over stored score
        let components = group.displayScore.split(separator: "-")
        if components.count == 2 {
            return (
                home: components[0].trimmingCharacters(in: .whitespaces),
                away: components[1].trimmingCharacters(in: .whitespaces)
            )
        }
        return (home: "0", away: "0")
    }
    
    private func constructEventDescription(for banter: BanterMoment) -> String {
        var description = group.momentType
        
        if group.minute > 0 {
            description += " \(group.minute)'"
        }
        
        // Add team name for context
        description += " • \(group.awayTeamName)"
        
        return description
    }
    
    private func cleanEventDescription(_ eventDesc: String) -> String {
        // Remove anything in parentheses including the parentheses
        var cleaned = eventDesc
        if let startIndex = cleaned.firstIndex(of: "("),
           let endIndex = cleaned.lastIndex(of: ")") {
            let range = startIndex...endIndex
            cleaned.removeSubrange(range)
        }
        // Trim whitespace
        return cleaned.trimmingCharacters(in: .whitespaces)
    }
    
    private func iconForMoment(_ moment: String) -> String {
        switch moment.lowercased() {
        case "pre-match": return "flag.checkered"
        case "goal": return "soccerball"
        case "red card": return "rectangle.fill"
        case "yellow card": return "rectangle.fill"
        case "post-match": return "flag.fill"
        default: return "clock"
        }
    }
    
    private func colorForMoment(_ moment: String) -> Color {
        switch moment.lowercased() {
        case "pre-match": return .blue
        case "goal": return .green
        case "red card": return .red
        case "yellow card": return .yellow
        case "post-match": return .purple
        default: return .secondary
        }
    }
}

#Preview {
    UnifiedBanterFeedView()
}
