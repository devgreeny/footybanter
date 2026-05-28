//
//  BanterFeedTab.swift
//  Banter
//
//  Match-grouped banter feed showing friends' posts
//

import SwiftUI

/// Represents banter moments for a specific event within a match
struct EventBanterGroup: Identifiable {
    let id: String // matchEventId
    let eventDescription: String
    let score: String
    let minute: Int
    let moments: [BanterMoment]
}

/// Represents a group of events for a specific match
struct MatchBanterGroup: Identifiable {
    let id: Int // matchId
    let match: Match
    let events: [EventBanterGroup]
    
    var mostRecentTimestamp: Date {
        events.flatMap { $0.moments }.map { $0.timestamp }.max() ?? Date.distantPast
    }
}

struct BanterFeedTab: View {
    @ObservedObject var momentStore = BanterMomentStore.shared
    @ObservedObject var friendManager = FriendManager.shared
    @State private var isRefreshing = false
    @State private var matchGroups: [MatchBanterGroup] = []
    @State private var isLoading = true
    @State private var userProfile: EnhancedUserProfile?
    @State private var expandedMatches: Set<Int> = [] // Track which matches are expanded
    @State private var showingPreMatchCamera = false
    @State private var selectedMatchForBanter: Match?
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    loadingView
                } else if matchGroups.isEmpty {
                    emptyStateView
                } else {
                    matchGroupedFeedView
                }
            }
            .navigationTitle("Banter Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !matchGroups.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button(role: .destructive) {
                                withAnimation {
                                    momentStore.deleteAllMoments()
                                    matchGroups = []
                                }
                            } label: {
                                Label("Delete All", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
            .task {
                await loadFeed()
            }
            .sheet(isPresented: $showingPreMatchCamera, onDismiss: {
                // Refresh feed when camera closes (user may have posted)
                Task {
                    await loadFeed()
                }
            }) {
                if let match = selectedMatchForBanter {
                    BanterCameraView(
                        matchEvent: nil, // Pre-match, so no event
                        match: match,
                        targetFriendNames: friendManager.friends
                            .filter { friend in
                                friend.selectedTeamName == match.teams.home.name ||
                                friend.selectedTeamName == match.teams.away.name
                            }
                            .map { $0.username }
                    )
                }
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading banter...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        ScrollView {
            VStack(spacing: 20) {
                Spacer()
                    .frame(height: 60)
                
                Image(systemName: "photo.stack")
                    .font(.system(size: 60))
                    .foregroundColor(.secondary)
                
                Text("No Banter Yet")
                    .font(.title3)
                    .fontWeight(.semibold)
                
                Text("When your friends capture banter during matches, their moments will appear here!")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                
                VStack(spacing: 12) {
                    Label("Organized by match", systemImage: "sportscourt.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Label("See all your friends' reactions", systemImage: "person.2.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Label("Dual camera capture", systemImage: "camera.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color.blue.opacity(0.1))
                .cornerRadius(12)
                .padding(.horizontal, 40)
                
                // Debug: Test data button
                Button {
                    Task {
                        await TestDataGenerator.shared.generateMockFriends()
                        await TestDataGenerator.shared.generateTestBanterMoments(count: 20) // Higher count for multiple events
                        await loadFeed()
                    }
                } label: {
                    Text("🧪 Generate Test Data")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.orange)
                        .cornerRadius(8)
                }
                .padding(.top, 12)
                
                Button {
                    TestDataGenerator.shared.clearTestData()
                    matchGroups = []
                } label: {
                    Text("Clear Test Data")
                        .font(.caption)
                        .foregroundColor(.red)
                }
                .padding(.top, 4)
                
                Spacer()
            }
        }
    }
    
    // MARK: - Match-Grouped Feed
    
    private var matchGroupedFeedView: some View {
        ScrollView {
            LazyVStack(spacing: 24) {
                ForEach(matchGroups) { matchGroup in
                    VStack(spacing: 16) {
                        // Match Header (tappable to collapse/expand)
                        Button {
                            withAnimation(.spring(response: 0.3)) {
                                if expandedMatches.contains(matchGroup.id) {
                                    expandedMatches.remove(matchGroup.id)
                                } else {
                                    expandedMatches.insert(matchGroup.id)
                                }
                            }
                        } label: {
                            MatchHeaderView(
                                match: matchGroup.match,
                                userProfile: userProfile,
                                isExpanded: expandedMatches.contains(matchGroup.id)
                            )
                        }
                        .buttonStyle(.plain)
                        
                        // Events within this match (shown only if expanded)
                        if expandedMatches.contains(matchGroup.id) {
                            if matchGroup.events.isEmpty {
                                // Pre-Match Banter Section (no events yet)
                                PreMatchBanterSection(
                                    match: matchGroup.match,
                                    friends: friendManager.friends,
                                    userProfile: userProfile,
                                    onPostBanter: {
                                        selectedMatchForBanter = matchGroup.match
                                        showingPreMatchCamera = true
                                    }
                                )
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            } else {
                                // Match has banter - show events
                                ForEach(matchGroup.events) { event in
                                    VStack(spacing: 12) {
                                        // Event subheader
                                        EventSubheader(event: event)
                                        
                                        // Tinder-style swipe through posts for THIS event
                                        MatchBanterCarousel(
                                            moments: event.moments,
                                            onDelete: { moment in
                                                momentStore.deleteMoment(moment)
                                                Task {
                                                    await loadFeed()
                                                }
                                            }
                                        )
                                    }
                                }
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .refreshable {
            await loadFeed()
        }
    }
    
    // MARK: - Data Loading
    
    private func loadFeed() async {
        isLoading = true
        
        // Load user profile
        await loadUserProfile()
        
        // Load friends
        await loadFriends()
        
        // STEP 1: Fetch ALL banter moments from friends (no team filtering)
        var allMoments: [BanterMoment] = []
        
        do {
            allMoments = try await BanterManager.shared.fetchRecentBantersFromFriends(limit: 100)
            print("✅ Loaded \(allMoments.count) banters from friends (all matches)")
        } catch {
            print("❌ Failed to fetch friend banters: \(error)")
        }
        
        // STEP 2: Group banter by match and create match groups
        let matchesGrouped = Dictionary(grouping: allMoments) { $0.matchId }
        var newMatchGroups: [MatchBanterGroup] = []
        
        for (matchId, matchMoments) in matchesGrouped {
            
            // Fetch match data
            if let match = await fetchMatch(matchId: matchId) {
                // Group moments by event within this match
                let eventsGrouped = Dictionary(grouping: matchMoments) { moment -> String in
                    moment.matchEventId ?? "general_\(moment.minute)"
                }
                
                // Create event groups
                var eventGroups: [EventBanterGroup] = []
                for (eventId, eventMoments) in eventsGrouped {
                    // Use first moment's data for the event header
                    let firstMoment = eventMoments[0]
                    let eventGroup = EventBanterGroup(
                        id: eventId,
                        eventDescription: firstMoment.eventDescription ?? "Event at \(firstMoment.minute)'",
                        score: firstMoment.score,
                        minute: firstMoment.minute,
                        moments: eventMoments.sorted { $0.timestamp > $1.timestamp }
                    )
                    eventGroups.append(eventGroup)
                }
                
                // Sort events by minute
                let sortedEvents = eventGroups.sorted { $0.minute < $1.minute }
                
                let group = MatchBanterGroup(
                    id: matchId,
                    match: match,
                    events: sortedEvents
                )
                newMatchGroups.append(group)
            } else {
                print("❌ Feed: Failed to fetch match \(matchId)")
            }
        }
        
        // Sort by most recent banter first
        let sortedGroups = newMatchGroups.sorted { group1, group2 in
            group1.mostRecentTimestamp > group2.mostRecentTimestamp
        }
        
        
        await MainActor.run {
            self.matchGroups = sortedGroups
            // Expand all matches by default on first load
            if self.expandedMatches.isEmpty {
                self.expandedMatches = Set(sortedGroups.map { $0.id })
            }
            self.isLoading = false
        }
    }
    
    private func loadUserProfile() async {
        do {
            guard let userId = EnhancedFirebaseManager.shared.currentUserId else { return }
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                await MainActor.run {
                    self.userProfile = profile
                }
            }
        } catch {
            print("❌ BanterFeedTab: Failed to load profile: \(error)")
        }
    }
    
    private func loadFriends() async {
        // Skip Firebase if we're in test mode
        if TestDataGenerator.shared.isTestMode {
            print("🧪 Test mode: Using mock friends, skipping Firebase fetch")
            return
        }
        
        await friendManager.fetchFriends()
        print("✅ Loaded \(friendManager.friends.count) friends for feed filtering")
    }
    
    private func fetchMatch(matchId: Int) async -> Match? {
        // First check if this is a test match
        if let mockMatch = TestDataGenerator.shared.mockMatches[matchId] {
            print("✅ Using mock match for ID \(matchId)")
            return mockMatch
        }
        
        // Otherwise fetch from Firebase
        do {
            let match = try await FirebaseMatchService.shared.fetchMatchById(matchId)
            return match
        } catch {
            print("❌ Failed to fetch match \(matchId): \(error)")
            return nil
        }
    }
    
    /// Fetch upcoming matches (next 7 days) for a set of teams
    private func fetchUpcomingMatchesForTeams(_ teamNames: Set<String>) async -> [Match] {
        guard !teamNames.isEmpty else { return [] }
        
        do {
            // Fetch matches for the next 7 days
            let now = Date()
            let weekFromNow = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
            
            let allMatches = try await FirebaseMatchService.shared.fetchMatchesInDateRange(
                startDate: now,
                endDate: weekFromNow
            )
            
            // Filter to only matches involving relevant teams
            let relevantMatches = allMatches.filter { match in
                teamNames.contains(match.teams.home.name) || teamNames.contains(match.teams.away.name)
            }
            
            // Only show upcoming/live matches (not finished)
            let upcomingMatches = relevantMatches.filter { match in
                !match.fixture.status.isFinished
            }
            
            return upcomingMatches
            
        } catch {
            print("❌ Failed to fetch upcoming matches: \(error)")
            return []
        }
    }
    
    /// Fetch the NEXT match for each team (limit: one match per team)
    private func fetchNextMatchForEachTeam(_ teamNames: Set<String>) async -> [Match] {
        guard !teamNames.isEmpty else { return [] }
        
        do {
            // Fetch matches from start of today to 30 days ahead
            // This ensures we include today's finished matches (until midnight)
            let now = Date()
            let startOfToday = Calendar.current.startOfDay(for: now)
            let monthFromNow = Calendar.current.date(byAdding: .day, value: 30, to: now) ?? now
            
            let allMatches = try await FirebaseMatchService.shared.fetchMatchesInDateRange(
                startDate: startOfToday,
                endDate: monthFromNow
            )
            
            // For each team, find their next match (earliest upcoming or live)
            var teamToNextMatch: [String: Match] = [:]
            
            for teamName in teamNames {
                // Find all matches for this team (home or away)
                let teamMatches = allMatches.filter { match in
                    guard match.teams.home.name == teamName || match.teams.away.name == teamName else {
                        return false
                    }
                    
                    // Include match if:
                    // 1. It's from today (show even if finished)
                    // 2. It's not finished (upcoming or live)
                    let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
                    let isToday = Calendar.current.isDateInToday(matchDate)
                    
                    return isToday || !match.fixture.status.isFinished
                }
                
                // Sort by timestamp and take the first (earliest)
                // This will be today's match if it exists, otherwise next upcoming
                if let nextMatch = teamMatches.sorted(by: { $0.timestamp < $1.timestamp }).first {
                    teamToNextMatch[teamName] = nextMatch
                }
            }
            
            // Deduplicate matches (one match can be the "next" match for two teams)
            let uniqueMatches = Array(Set(teamToNextMatch.values))
            
            return uniqueMatches.sorted { $0.timestamp < $1.timestamp }
            
        } catch {
            print("❌ Failed to fetch next matches for teams: \(error)")
            return []
        }
    }
}

#Preview {
    BanterFeedTab()
}
