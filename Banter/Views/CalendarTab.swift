//
//  CalendarTab.swift
//  Banter
//
//  Created by Noah Guarini on 11/2/25.
//

import SwiftUI

enum CalendarViewMode: String, CaseIterable {
    case favorites = "Favorites"
    case rivals = "Rivals"
    case allMatches = "All Matches"
}

struct CalendarTab: View {
    @ObservedObject var viewModel: FixturesViewModel
    @Binding var showTeamPicker: Bool
    @State private var selectedMode: CalendarViewMode = .favorites
    @State private var selectedMatch: Match?
    @State private var currentWeekStart: Date = CalendarTab.getCurrentWeekStart()
    @State private var allMatches: [Match] = []
    @State private var userProfile: EnhancedUserProfile?
    
    // Get Monday of current week
    static func getCurrentWeekStart() -> Date {
        let calendar = Calendar.current
        let today = Date()
        let weekday = calendar.component(.weekday, from: today)
        // weekday: 1 = Sunday, 2 = Monday, etc.
        let daysToSubtract = weekday == 1 ? 6 : weekday - 2 // Get to Monday
        return calendar.date(byAdding: .day, value: -daysToSubtract, to: calendar.startOfDay(for: today)) ?? today
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Week Navigation
                weekNavigationHeader
                Divider()
                
                // Mode Selector (2 tabs)
                Picker("View Mode", selection: $selectedMode) {
                    ForEach(CalendarViewMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                
                // Content based on selected mode
                if viewModel.isLoading {
                    loadingView
                } else if let error = viewModel.errorMessage {
                    errorView(message: error)
                } else if currentFixtures.isEmpty {
                    emptyStateView
                } else {
                    fixturesListView
                }
            }
            .navigationTitle("📅 Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await loadInitialData()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(viewModel.isLoading)
                }
            }
            .task {
                await loadUserProfile()
                await loadInitialData()
            }
            .sheet(item: $selectedMatch) { match in
                MatchDetailView(initialMatch: match)
            }
        }
    }
    
    // MARK: - Week Navigation
    
    private var weekNavigationHeader: some View {
        HStack {
            // Previous week button
            Button {
                currentWeekStart = Calendar.current.date(byAdding: .day, value: -7, to: currentWeekStart) ?? currentWeekStart
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Prev")
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }
            
            Spacer()
            
            // Current week display
            VStack(spacing: 2) {
                Text(weekRangeText)
                    .font(.headline)
                    .fontWeight(.bold)
                
                if isCurrentWeek {
                    Text("This Week")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }
            
            Spacer()
            
            // Next week button
            Button {
                currentWeekStart = Calendar.current.date(byAdding: .day, value: 7, to: currentWeekStart) ?? currentWeekStart
            } label: {
                HStack(spacing: 4) {
                    Text("Next")
                    Image(systemName: "chevron.right")
                }
                .font(.subheadline)
                .foregroundColor(.blue)
            }
        }
        .padding()
        .background(Color(.systemGray6))
    }
    
    private var weekRangeText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        
        let endDate = Calendar.current.date(byAdding: .day, value: 6, to: currentWeekStart) ?? currentWeekStart
        
        let startStr = formatter.string(from: currentWeekStart)
        let endStr = formatter.string(from: endDate)
        
        return "\(startStr) - \(endStr)"
    }
    
    private var isCurrentWeek: Bool {
        let thisWeekStart = CalendarTab.getCurrentWeekStart()
        let calendar = Calendar.current
        return calendar.isDate(currentWeekStart, inSameDayAs: thisWeekStart)
    }
    
    // MARK: - Fixtures List
    
    private var fixturesListView: some View {
        ScrollView {
            LazyVStack(spacing: 20, pinnedViews: [.sectionHeaders]) {
                ForEach(currentFixturesByDate, id: \.date) { dateGroup in
                    fixtureSection(for: dateGroup)
                }
            }
            .padding(.vertical)
        }
        .refreshable {
            await loadInitialData()
        }
    }
    
    private func fixtureSection(for dateGroup: (date: Date, fixtures: [Match])) -> some View {
        Section {
            VStack(spacing: 12) {
                ForEach(dateGroup.fixtures) { match in
                    // Show rival indicator for any rival match, regardless of tab
                    let isRival = viewModel.isRivalMatch(match)
                    let rivalTeams = viewModel.getRivalTeamsInMatch(match)
                    let likedTeams = getLikedTeamsInMatch(match)
                    let userTeamName = userProfile?.mainTeam.name ?? viewModel.selectedTeam.name
                    CalendarFixtureCard(
                        match: match,
                        isRivalMatch: isRival,
                        rivalTeams: rivalTeams,
                        likedTeams: likedTeams,
                        userTeamName: userTeamName,
                        onTap: {
                            selectedMatch = match
                        }
                    )
                }
            }
            .padding(.horizontal)
        } header: {
            sectionHeader(for: dateGroup)
        }
    }
    
    private func getLikedTeamsInMatch(_ match: Match) -> Set<String> {
        var likedTeamNames: [String] = []
        if let profile = userProfile {
            likedTeamNames = profile.likedTeams.map { $0.name }
        }
        
        var teamsInMatch = Set<String>()
        if likedTeamNames.contains(match.teams.home.name) {
            teamsInMatch.insert(match.teams.home.name)
        }
        if likedTeamNames.contains(match.teams.away.name) {
            teamsInMatch.insert(match.teams.away.name)
        }
        return teamsInMatch
    }
    
    private func sectionHeader(for dateGroup: (date: Date, fixtures: [Match])) -> some View {
        HStack {
            Text(formatDate(dateGroup.date))
                .font(.headline)
                .fontWeight(.bold)
            
            Spacer()
            
            let count = dateGroup.fixtures.count
            let matchText = count == 1 ? "match" : "matches"
            Text("\(count) \(matchText)")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.systemGray5))
                .cornerRadius(8)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading fixtures...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxHeight: .infinity)
    }
    
    // MARK: - Error View
    
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 50))
                .foregroundColor(.orange)
            
            Text("Error")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                Task {
                    await loadInitialData()
                }
            } label: {
                Text("Try Again")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.green)
                    .cornerRadius(10)
            }
        }
        .frame(maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: emptyStateIcon)
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            
            Text(emptyStateTitle)
                .font(.title3)
                .fontWeight(.semibold)
            
            Text(emptyStateMessage)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                Task {
                    await loadInitialData()
                }
            } label: {
                Text("Refresh")
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
        }
        .frame(maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Computed Properties
    
    private var currentWeekEnd: Date {
        Calendar.current.date(byAdding: .day, value: 7, to: currentWeekStart) ?? currentWeekStart
    }
    
    private var currentFixtures: [Match] {
        let startTimestamp = Int(currentWeekStart.timeIntervalSince1970)
        let endTimestamp = Int(currentWeekEnd.timeIntervalSince1970)
        
        let weekMatches = allMatches.filter { match in
            match.timestamp >= startTimestamp && match.timestamp < endTimestamp
        }
        
        let favoriteTeams = UserPreferences.shared.favoriteTeams
        
        switch selectedMode {
        case .favorites:
            // Show matches for user's selected team and favorite teams
            return weekMatches.filter { match in
                let homeTeam = match.teams.home.name
                let awayTeam = match.teams.away.name
                let userTeam = viewModel.selectedTeam.name
                
                return homeTeam == userTeam || awayTeam == userTeam ||
                       favoriteTeams.contains(homeTeam) || favoriteTeams.contains(awayTeam)
            }
        case .rivals:
            // Show matches for rival/hatewatch teams
            return weekMatches.filter { match in
                viewModel.isRivalMatch(match)
            }
        case .allMatches:
            // Show all matches
            return weekMatches
        }
    }
    
    private var currentFixturesByDate: [(date: Date, fixtures: [Match])] {
        let fixtures = currentFixtures
        let grouped = Dictionary(grouping: fixtures) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, fixtures: $0.value) }
    }
    
    private var emptyStateIcon: String {
        switch selectedMode {
        case .favorites:
            return "star.fill"
        case .rivals:
            return "flame.fill"
        case .allMatches:
            return "calendar.badge.clock"
        }
    }
    
    private var emptyStateTitle: String {
        switch selectedMode {
        case .favorites:
            return "No Favorite Matches"
        case .rivals:
            return "No Rival Matches"
        case .allMatches:
            return "No Matches This Week"
        }
    }
    
    private var emptyStateMessage: String {
        switch selectedMode {
        case .favorites:
            return "Your favorite teams don't have matches this week"
        case .rivals:
            return "Your rival teams don't have matches this week"
        case .allMatches:
            return "No other Premier League matches scheduled this week"
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadUserProfile() async {
        do {
            guard let userId = EnhancedFirebaseManager.shared.currentUserId else { return }
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                await MainActor.run {
                    self.userProfile = profile
                    print("✅ CalendarTab: Profile loaded for filtering")
                }
            }
        } catch {
            print("❌ CalendarTab: Failed to load profile: \(error)")
        }
    }
    
    private func loadInitialData() async {
        do {
            // Fetch ALL matches from all supported leagues
            let matches = try await FirebaseMatchService.shared.fetchAllLeaguesMatches()
            
            await MainActor.run {
                allMatches = matches
                print("📅 Loaded \(allMatches.count) Premier League matches for calendar")
            }
        } catch {
            await MainActor.run {
                viewModel.errorMessage = "Failed to load matches: \(error.localizedDescription)"
            }
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else if calendar.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) {
            // This week
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "EEEE, MMMM d"
            return formatter.string(from: date)
        }
    }
}

#Preview {
    CalendarTab(
        viewModel: FixturesViewModel(),
        showTeamPicker: .constant(false)
    )
}



