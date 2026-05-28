//
//  MomentDetailView.swift
//  Banter
//
//  Shows all banters for a specific moment with Friends/Public toggle
//

import SwiftUI
import FirebaseFirestore
import Combine

enum MomentFeedTab: String, CaseIterable {
    case friends = "Friends"
    case publicTab = "Public"
}

// MARK: - Moment Detail View

struct MomentDetailView: View {
    let moment: GameMoment
    let match: Match
    let friendUserIds: Set<String>
    
    @StateObject private var voteManager = VoteManager.shared
    @State private var banters: [BanterMoment]
    @State private var isLoading = false
    @State private var userTeamLogos: [String: String] = [:]
    @State private var userUsernames: [String: String] = [:]
    @State private var showingCamera = false
    @State private var selectedTab: MomentFeedTab = .publicTab
    
    init(moment: GameMoment, match: Match, friendUserIds: Set<String> = []) {
        self.moment = moment
        self.match = match
        self.friendUserIds = friendUserIds
        self._banters = State(initialValue: moment.banters)
        
        // Default to Friends tab if there are friend banters (or your own)
        let currentUserId = FirebaseManager.shared.currentUserId
        let hasFriendBanters = moment.banters.contains { banter in
            let posterId = banter.userId ?? ""
            return friendUserIds.contains(posterId) || posterId == currentUserId
        }
        self._selectedTab = State(initialValue: hasFriendBanters ? .friends : .publicTab)
    }
    
    /// Create a MatchEvent from the current moment for the camera view
    private func createMatchEvent() -> MatchEvent? {
        // Pre-match moments don't have an event
        guard moment.minute > 0 else { return nil }
        
        // Determine event type from moment type
        let eventType: BanterEventType
        switch moment.momentType {
        case .goal: eventType = .goal
        case .redCard: eventType = .card
        case .fullTime: eventType = .finalWhistle
        default: eventType = .goal
        }
        
        // Use the score at the time of the moment (stored in GameMoment)
        return MatchEvent(
            id: moment.id,
            matchId: moment.matchId,
            timestamp: Date(),
            minute: moment.minute,
            eventType: eventType,
            description: moment.eventDescription ?? moment.label,
            homeScore: moment.homeScore,
            awayScore: moment.awayScore
        )
    }
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    // Friend banters subset (includes your own posts)
    private var friendBanters: [BanterMoment] {
        banters.filter { banter in
            let posterId = banter.userId ?? ""
            return friendUserIds.contains(posterId) || posterId == currentUserId
        }
    }
    
    // Sorted banters for current tab (upvotes desc, then recency)
    private var sortedBantersForTab: [BanterMoment] {
        let bantersToSort = selectedTab == .friends ? friendBanters : banters
        return bantersToSort.sorted { b1, b2 in
            if b1.voteScore != b2.voteScore {
                return b1.voteScore > b2.voteScore
            }
            return b1.timestamp > b2.timestamp
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Fixed header section (NOT in ScrollView)
            VStack(spacing: 12) {
                miniGameHeader
                    .padding(.horizontal)
                
                momentHeader
                    .padding(.horizontal)
                
                feedToggle
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
            .background(Color(.systemGroupedBackground))
            
            // Scrollable content
            ScrollView {
                VStack(spacing: 16) {
                    if sortedBantersForTab.isEmpty {
                        emptyBantersView
                    } else {
                        bantersList
                    }
                }
                .padding(.vertical)
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(moment.label)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingCamera = true
                } label: {
                    Image(systemName: "camera.fill")
                }
            }
        }
        .task {
            await loadUserData()
            await loadVotes()
        }
        .refreshable {
            await refreshBanters()
        }
        .sheet(isPresented: $showingCamera) {
            BanterCameraView(
                matchEvent: createMatchEvent(),
                match: match,
                targetFriendNames: []
            )
        }
    }
    
    // MARK: - Mini Game Header
    
    private var miniGameHeader: some View {
        HStack(spacing: 12) {
            // Home team
            TeamLogo(logoURL: match.teams.home.logo, size: 32)
            
            // Score
            if match.fixture.status.isPending {
                Text("vs")
                    .font(.headline)
                    .foregroundColor(.secondary)
            } else {
                let home = match.goals.home ?? 0
                let away = match.goals.away ?? 0
                Text("\(home) - \(away)")
                    .font(.headline)
                    .fontWeight(.bold)
            }
            
            // Away team
            TeamLogo(logoURL: match.teams.away.logo, size: 32)
            
            Spacer()
            
            // Status badge
            if match.fixture.status.isLive {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 6, height: 6)
                    Text(match.displayMinute)
                        .font(.caption)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.red)
            } else if match.fixture.status.isFinished {
                Text("FT")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    // MARK: - Moment Header
    
    private var momentHeader: some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                Circle()
                    .fill(momentColor.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: moment.momentType.icon)
                    .font(.title3)
                    .foregroundColor(momentColor)
            }
            
            // Label
            VStack(alignment: .leading, spacing: 2) {
                Text(moment.label)
                    .font(.title3)
                    .fontWeight(.bold)
                
                Text("\(banters.count) banters")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Feed Toggle
    
    private var feedToggle: some View {
        HStack(spacing: 12) {
            // Friends button
            Button {
                selectedTab = .friends
            } label: {
                Text("Friends (\(friendBanters.count))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(selectedTab == .friends ? Color.blue : Color(.systemGray5))
                    .foregroundColor(selectedTab == .friends ? .white : .primary)
                    .cornerRadius(20)
            }
            .buttonStyle(.borderless)
            
            // Public button
            Button {
                selectedTab = .publicTab
            } label: {
                Text("Public (\(banters.count))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(selectedTab == .publicTab ? Color.blue : Color(.systemGray5))
                    .foregroundColor(selectedTab == .publicTab ? .white : .primary)
                    .cornerRadius(20)
            }
            .buttonStyle(.borderless)
            
            Spacer()
        }
    }
    
    // MARK: - Empty View
    
    private var emptyBantersView: some View {
        VStack(spacing: 16) {
            Image(systemName: selectedTab == .friends ? "person.2" : "camera")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            if selectedTab == .friends {
                Text("No friend banters")
                    .font(.headline)
                
                Text("None of your friends have posted for this moment yet")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                
                Button {
                    selectedTab = .publicTab
                } label: {
                    Text("View Public Banters")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.blue)
                }
            } else {
                Text("No banters yet")
                    .font(.headline)
                
                Text("Be the first to react to this moment!")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding(40)
    }
    
    // MARK: - Banters List
    
    private var bantersList: some View {
        LazyVStack(spacing: 16) {
            ForEach(sortedBantersForTab) { banter in
                ZStack(alignment: .topTrailing) {
                    BanterMomentCard(
                        moment: banter,
                        userTeamLogo: userTeamLogos[banter.userId ?? ""],
                        username: userUsernames[banter.userId ?? ""] ?? banter.username,
                        homeTeamLogo: match.teams.home.logo,
                        awayTeamLogo: match.teams.away.logo,
                        onDelete: {
                            Task {
                                await refreshBanters()
                            }
                        }
                    )
                    
                    // Friend badge (show in both tabs if author is a friend)
                    if let userId = banter.userId, friendUserIds.contains(userId) {
                        Text("FRIEND")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue)
                            .cornerRadius(8)
                            .padding(8)
                    }
                }
            }
        }
        .padding(.horizontal)
    }
    
    // MARK: - Helpers
    
    private var momentColor: Color {
        switch moment.momentType.color {
        case "blue": return .blue
        case "green": return .green
        case "red": return .red
        case "orange": return .orange
        case "purple": return .purple
        default: return .gray
        }
    }
    
    private func loadUserData() async {
        // Load user profiles for team logos and usernames
        let allUserIds = Set(banters.compactMap { $0.userId })
        for uid in allUserIds {
            do {
                if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: uid) {
                    await MainActor.run {
                        if let logo = MultiLeagueTeams.getTeamLogo(teamId: profile.mainTeam.id) {
                            userTeamLogos[uid] = logo
                        }
                        userUsernames[uid] = profile.username
                    }
                }
            } catch {
                print("❌ Failed to load profile for \(uid): \(error)")
            }
        }
    }
    
    private func loadVotes() async {
        let banterIds = banters.map { $0.id.uuidString }
        if !banterIds.isEmpty {
            do {
                try await voteManager.fetchUserVotes(banterIds: banterIds)
                try await voteManager.fetchVoteStats(banterIds: banterIds)
            } catch {
                print("❌ Failed to load votes: \(error)")
            }
        }
    }
    
    private func refreshBanters() async {
        isLoading = true
        
        do {
            let db = Firestore.firestore()
            
            // Re-fetch banters for this moment
            let snapshot = try await db.collection("banterMoments")
                .whereField("matchId", isEqualTo: moment.matchId)
                .whereField("minute", isEqualTo: moment.minute)
                .order(by: "timestamp", descending: false)
                .getDocuments()
            
            await MainActor.run {
                banters = snapshot.documents.compactMap { doc in
                    BanterMoment(from: doc.data())
                }
            }
            
            await loadUserData()
            await loadVotes()
            
        } catch {
            print("❌ Failed to refresh banters: \(error)")
        }
        
        await MainActor.run {
            isLoading = false
        }
    }
}

#Preview {
    NavigationView {
        MomentDetailView(
            moment: GameMoment(
                id: "123_45_goal",
                matchId: 123,
                label: "Goal – Saka 45'",
                minute: 45,
                momentType: .goal,
                banters: [],
                eventDescription: "Bukayo Saka scored, assisted by Martin Ødegaard",
                homeScore: 1,
                awayScore: 0
            ),
            match: Match(
                id: 123,
                referee: nil,
                timezone: "UTC",
                date: "2025-12-04",
                timestamp: Int(Date().timeIntervalSince1970),
                fixture: Fixture(
                    id: 123,
                    referee: nil,
                    timezone: nil,
                    date: nil,
                    timestamp: nil,
                    status: MatchStatus(long: "Match Finished", short: "FT", elapsed: 90)
                ),
                league: MatchLeague(
                    id: 39,
                    name: "Premier League",
                    country: "England",
                    logo: nil,
                    flag: nil,
                    season: 2025,
                    round: "Round 15"
                ),
                teams: Teams(
                    home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: true),
                    away: TeamInfo(id: 47, name: "Tottenham", logo: nil, winner: false)
                ),
                goals: Goals(home: 3, away: 1),
                score: Score(
                    halftime: Goals(home: 1, away: 0),
                    fulltime: Goals(home: 3, away: 1),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            friendUserIds: []
        )
    }
}
