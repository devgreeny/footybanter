//
//  GamesTab.swift
//  Banter
//
//  Created by AI Assistant
//

import SwiftUI

enum GamesViewMode: String, CaseIterable {
    case favorites = "Favorites"
    case rivals = "Rivals"
    case allMatches = "All Matches"
}

enum DateViewMode: String, CaseIterable {
    case daily = "Day"
    case weekly = "Week"
}

enum LeagueFilter: String, CaseIterable, Identifiable {
    case premierLeague = "PL"
    case laLiga = "La Liga"
    case ligue1 = "Ligue 1"
    case serieA = "Serie A"
    case bundesliga = "Bundesliga"
    case championship = "Championship"
    
    var id: String { rawValue }
    
    var leagueId: Int {
        switch self {
        case .premierLeague: return 39
        case .laLiga: return 140
        case .ligue1: return 61
        case .serieA: return 135
        case .bundesliga: return 78
        case .championship: return 40
        }
    }
}

enum StatusFilter: String, CaseIterable, Identifiable {
    case live = "Live"
    case fullTime = "Full Time"
    
    var id: String { rawValue }
}

struct GamesTab: View {
    @ObservedObject var viewModel: FixturesViewModel
    @StateObject private var liveMonitor = LiveMatchMonitor.shared
    @State private var selectedMode: GamesViewMode = .favorites
    @State private var dateViewMode: DateViewMode = .daily  // NEW: Daily/Weekly toggle
    @State private var selectedLeagueFilters: Set<LeagueFilter> = []
    @State private var selectedStatusFilters: Set<StatusFilter> = []
    @State private var selectedMatch: Match?
    @State private var allMatches: [Match] = []
    @State private var showTeamPicker = false
    @State private var otherTeamFilter: PremierLeagueTeam?
    @State private var currentDate: Date = Date()  // Changed from currentWeekStart
    @State private var userProfile: EnhancedUserProfile?
    @State private var selectedTeamFilter: Team?  // NEW: Team-specific filter
    @State private var showingTeamFilterPicker = false  // NEW: Show team picker
    @State private var showUCLOnly = false  // NEW: UCL filter
    @State private var teamSearchText = ""  // NEW: Search text for team picker
    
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
                // Mode Selector (3 tabs)
                Picker("View Mode", selection: $selectedMode) {
                    ForEach(GamesViewMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding()
                
                // Date View Mode Selector (Day/Week)
                Picker("Date View", selection: $dateViewMode) {
                    ForEach(DateViewMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)
                
                // Date navigation (day or week based on mode)
                dateNavigationHeader
                
                // Filter bubbles
                filterBubblesView
                
                // Content based on selected mode
                if viewModel.isLoading {
                    loadingView
                } else if let error = viewModel.errorMessage {
                    errorView(message: error)
                } else {
                    contentView
                }
            }
            .navigationTitle("Games")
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
                liveMonitor.startMonitoring()
            }
            .onDisappear {
                liveMonitor.stopMonitoring()
            }
            .sheet(item: $selectedMatch) { match in
                MatchDetailView(initialMatch: match)
            }
            .sheet(isPresented: $showingTeamFilterPicker) {
                teamFilterPickerSheet
            }
        }
    }
    
    // MARK: - Content Views
    
    @ViewBuilder
    private var contentView: some View {
        switch selectedMode {
        case .favorites:
            favoritesView
        case .rivals:
            rivalsView
        case .allMatches:
            allMatchesView
        }
    }
    
    // MARK: - Favorites View
    
    private var favoritesView: some View {
        ScrollView {
            VStack(spacing: 0) {
                let matches = getFavoriteMatches()
                
                if matches.isEmpty {
                    emptyStateView(
                        title: "No Matches",
                        message: "No matches scheduled for your team or rivals"
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(groupMatchesByDate(matches), id: \.date) { dateGroup in
                            fixtureSection(for: dateGroup)
                        }
                    }
                }
            }
        }
        .refreshable {
            await loadInitialData()
        }
    }
    
    // MARK: - Rivals View
    
    private var rivalsView: some View {
        ScrollView {
            VStack(spacing: 0) {
                let matches = getRivalMatches()
                
                if matches.isEmpty {
                    emptyStateView(
                        title: "No Rival Matches",
                        message: "No matches scheduled for your rival teams this week"
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(groupMatchesByDate(matches), id: \.date) { dateGroup in
                            fixtureSection(for: dateGroup)
                        }
                    }
                }
            }
        }
        .refreshable {
            await loadInitialData()
        }
    }
    
    // MARK: - All Matches View
    
    private var allMatchesView: some View {
        ScrollView {
            VStack(spacing: 0) {
                let matches = getAllMatches()
                
                if matches.isEmpty {
                    emptyStateView(
                        title: "No Matches",
                        message: "No matches scheduled this week"
                    )
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(groupMatchesByDate(matches), id: \.date) { dateGroup in
                            fixtureSection(for: dateGroup)
                        }
                    }
                }
            }
        }
        .refreshable {
            await loadInitialData()
        }
    }
    
    // MARK: - Date Navigation Header
    
    private var dateNavigationHeader: some View {
        VStack(spacing: 8) {
            HStack {
                // Previous button
                Button {
                    let daysToAdd = dateViewMode == .daily ? -1 : -7
                    currentDate = Calendar.current.date(byAdding: .day, value: daysToAdd, to: currentDate) ?? currentDate
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                        Text("Prev")
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
                
                Spacer()
                
                // Current date/week display
                VStack(spacing: 2) {
                    Text(dateRangeText)
                        .font(.headline)
                        .fontWeight(.bold)
                    
                    if isCurrentDateRange {
                        Text(dateViewMode == .daily ? "Today" : "This Week")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
                
                Spacer()
                
                // Next button
                Button {
                    let daysToAdd = dateViewMode == .daily ? 1 : 7
                    currentDate = Calendar.current.date(byAdding: .day, value: daysToAdd, to: currentDate) ?? currentDate
                } label: {
                    HStack(spacing: 4) {
                        Text("Next")
                        Image(systemName: "chevron.right")
                    }
                    .font(.subheadline)
                    .foregroundColor(.blue)
                }
            }
            
            // Return to today/this week button
            if !isCurrentDateRange {
                Button {
                    currentDate = dateViewMode == .daily ? Date() : GamesTab.getCurrentWeekStart()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.left")
                        Text(dateViewMode == .daily ? "Return to Today" : "Return to This Week")
                    }
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
    }
    
    private var dateRangeText: String {
        let formatter = DateFormatter()
        
        if dateViewMode == .daily {
            // Daily view: Just show the single date
            formatter.dateFormat = "EEEE, MMM d"  // "Monday, Nov 25"
            return formatter.string(from: currentDate)
        } else {
            // Weekly view: Show date range
            let calendar = Calendar.current
            let weekStart = calendar.startOfWeek(for: currentDate)
            let weekEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
            
            formatter.dateFormat = "MMM d"
            let startString = formatter.string(from: weekStart)
            let endString = formatter.string(from: weekEnd)
            
            return "\(startString) - \(endString)"
        }
    }
    
    private var isCurrentDateRange: Bool {
        let calendar = Calendar.current
        let today = Date()
        
        if dateViewMode == .daily {
            return calendar.isDate(currentDate, inSameDayAs: today)
        } else {
            let thisWeekStart = GamesTab.getCurrentWeekStart()
            let weekStart = calendar.startOfWeek(for: currentDate)
            return calendar.isDate(weekStart, equalTo: thisWeekStart, toGranularity: .day)
        }
    }
    
    private var currentDateRangeStart: Date {
        if dateViewMode == .daily {
            return Calendar.current.startOfDay(for: currentDate)
        } else {
            return Calendar.current.startOfWeek(for: currentDate)
        }
    }
    
    private var currentDateRangeEnd: Date {
        let calendar = Calendar.current
        if dateViewMode == .daily {
            return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: currentDate)) ?? currentDate
        } else {
            let weekStart = calendar.startOfWeek(for: currentDate)
            return calendar.date(byAdding: .day, value: 7, to: weekStart) ?? currentDate
        }
    }
    
    // MARK: - Team Filter Picker Sheet
    
    private var filteredTeamsByLeague: [LeagueTeams] {
        guard !teamSearchText.isEmpty else {
            return MultiLeagueTeams.leagues
        }
        
        return MultiLeagueTeams.leagues.compactMap { league in
            let filteredTeams = league.teams.filter { team in
                team.name.localizedCaseInsensitiveContains(teamSearchText)
            }
            
            if filteredTeams.isEmpty {
                return nil
            }
            
            return LeagueTeams(
                leagueId: league.leagueId,
                leagueName: league.leagueName,
                leagueLogo: league.leagueLogo,
                teams: filteredTeams
            )
        }
    }
    
    private var teamFilterPickerSheet: some View {
        NavigationView {
            List {
                ForEach(filteredTeamsByLeague, id: \.leagueId) { league in
                    Section(header: Text(league.leagueName)) {
                        ForEach(league.teams) { team in
                            Button {
                                selectedTeamFilter = team
                                showingTeamFilterPicker = false
                                teamSearchText = ""  // Clear search on selection
                            } label: {
                                HStack {
                                    TeamLogo(logoURL: team.logo, size: 32)
                                    Text(team.name)
                                        .foregroundColor(.primary)
                                    Spacer()
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $teamSearchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search teams...")
            .navigationTitle("Filter by Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showingTeamFilterPicker = false
                        teamSearchText = ""  // Clear search on cancel
                    }
                }
            }
        }
    }
    
    // MARK: - Filter Bubbles
    
    private var filterBubblesView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // UCL Filter
                FilterBubble(
                    title: "⚽ UCL",
                    isSelected: showUCLOnly,
                    onTap: {
                        showUCLOnly.toggle()
                    }
                )
                
                // Team Filter (with picker)
                FilterBubble(
                    title: selectedTeamFilter != nil ? selectedTeamFilter!.name : "+ Team",
                    isSelected: selectedTeamFilter != nil,
                    onTap: {
                        if selectedTeamFilter != nil {
                            // Clear filter if already selected
                            selectedTeamFilter = nil
                        } else {
                            // Show team picker
                            showingTeamFilterPicker = true
                        }
                    }
                )
                
                // League filters
                ForEach(LeagueFilter.allCases) { filter in
                    FilterBubble(
                        title: filter.rawValue,
                        isSelected: selectedLeagueFilters.contains(filter),
                        onTap: {
                            if selectedLeagueFilters.contains(filter) {
                                selectedLeagueFilters.remove(filter)
                            } else {
                                selectedLeagueFilters.insert(filter)
                            }
                        }
                    )
                }
                
                // Status filters
                ForEach(StatusFilter.allCases) { filter in
                    FilterBubble(
                        title: filter.rawValue,
                        isSelected: selectedStatusFilters.contains(filter),
                        onTap: {
                            if selectedStatusFilters.contains(filter) {
                                selectedStatusFilters.remove(filter)
                            } else {
                                selectedStatusFilters.insert(filter)
                            }
                        }
                    )
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
        }
        .background(Color(.systemBackground))
    }
    
    
    // MARK: - Fixture Section
    
    private func fixtureSection(for dateGroup: (date: Date, fixtures: [Match])) -> some View {
        Section {
            VStack(spacing: 12) {
                ForEach(dateGroup.fixtures) { match in
                    let isRival = viewModel.isRivalMatch(match)
                    let rivalTeams = getHatedTeamsInMatch(match)  // Use new function with userProfile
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
    
    private func getHatedTeamsInMatch(_ match: Match) -> Set<String> {
        var hatedTeamNames: [String] = []
        if let profile = userProfile {
            hatedTeamNames = profile.hatedTeams.map { $0.name }
        }
        
        var teamsInMatch = Set<String>()
        if hatedTeamNames.contains(match.teams.home.name) {
            teamsInMatch.insert(match.teams.home.name)
        }
        if hatedTeamNames.contains(match.teams.away.name) {
            teamsInMatch.insert(match.teams.away.name)
        }
        return teamsInMatch
    }
    
    private func sectionHeader(for dateGroup: (date: Date, fixtures: [Match])) -> some View {
        HStack {
            Text(formatDate(dateGroup.date))
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }
    
    
    // MARK: - Helper Methods
    
    private func getFavoriteMatches() -> [Match] {
        let startTimestamp = Int(currentDateRangeStart.timeIntervalSince1970)
        let endTimestamp = Int(currentDateRangeEnd.timeIntervalSince1970)
        
        // Get favorite team names from profile (main team + liked teams)
        var favoriteTeamNames: [String] = []
        if let profile = userProfile {
            favoriteTeamNames.append(profile.mainTeam.name)
            favoriteTeamNames.append(contentsOf: profile.likedTeams.map { $0.name })
        } else {
            // Fallback to old system if profile not loaded
            favoriteTeamNames = UserPreferences.shared.favoriteTeams
            if let team = UserPreferences.shared.selectedTeam {
                favoriteTeamNames.append(team.name)
            }
        }
        
        // Combine live matches with scheduled matches, filtered by week
        var matches = allMatches.filter { match in
            let homeTeam = match.teams.home.name
            let awayTeam = match.teams.away.name
            let isFavorite = favoriteTeamNames.contains(homeTeam) || favoriteTeamNames.contains(awayTeam)
            let isInWeek = match.timestamp >= startTimestamp && match.timestamp < endTimestamp
            return isFavorite && isInWeek
        }
        
        // Add live matches from monitor if they're in the current week
        for liveMatch in liveMonitor.liveMatches {
            let homeTeam = liveMatch.teams.home.name
            let awayTeam = liveMatch.teams.away.name
            let isFavorite = favoriteTeamNames.contains(homeTeam) || favoriteTeamNames.contains(awayTeam)
            let isInWeek = liveMatch.timestamp >= startTimestamp && liveMatch.timestamp < endTimestamp
            
            if isFavorite && isInWeek {
                // Remove duplicate if exists
                matches.removeAll { $0.id == liveMatch.id }
                // Add live version
                matches.append(liveMatch)
            }
        }
        
        // Apply filters
        matches = applyFilters(to: matches)
        
        // Sort chronologically (live matches will be at top naturally)
        return matches.sorted { $0.timestamp < $1.timestamp }
    }
    
    private func getRivalMatches() -> [Match] {
        let startTimestamp = Int(currentDateRangeStart.timeIntervalSince1970)
        let endTimestamp = Int(currentDateRangeEnd.timeIntervalSince1970)
        
        // Get hated team names from profile
        var hatedTeamNames: [String] = []
        if let profile = userProfile {
            hatedTeamNames = profile.hatedTeams.map { $0.name }
        } else {
            // Fallback to old system if profile not loaded
            hatedTeamNames = UserPreferences.shared.customRivals
        }
        
        // Combine live matches with scheduled matches, filtered by week
        var matches = allMatches.filter { match in
            let homeTeam = match.teams.home.name
            let awayTeam = match.teams.away.name
            let isRival = hatedTeamNames.contains(homeTeam) || hatedTeamNames.contains(awayTeam)
            let isInWeek = match.timestamp >= startTimestamp && match.timestamp < endTimestamp
            return isRival && isInWeek
        }
        
        // Add live matches from monitor if they're in the current week
        for liveMatch in liveMonitor.liveMatches {
            let homeTeam = liveMatch.teams.home.name
            let awayTeam = liveMatch.teams.away.name
            let isRival = hatedTeamNames.contains(homeTeam) || hatedTeamNames.contains(awayTeam)
            let isInWeek = liveMatch.timestamp >= startTimestamp && liveMatch.timestamp < endTimestamp
            
            if isRival && isInWeek {
                // Remove duplicate if exists
                matches.removeAll { $0.id == liveMatch.id }
                // Add live version
                matches.append(liveMatch)
            }
        }
        
        // Apply filters
        matches = applyFilters(to: matches)
        
        // Sort chronologically
        return matches.sorted { $0.timestamp < $1.timestamp }
    }
    
    private func getAllMatches() -> [Match] {
        let startTimestamp = Int(currentDateRangeStart.timeIntervalSince1970)
        let endTimestamp = Int(currentDateRangeEnd.timeIntervalSince1970)
        
        // Combine live matches with scheduled matches, filtered by week
        var matches = allMatches.filter { match in
            match.timestamp >= startTimestamp && match.timestamp < endTimestamp
        }
        
        // Add live matches from monitor if they're in the current week
        for liveMatch in liveMonitor.liveMatches {
            let isInWeek = liveMatch.timestamp >= startTimestamp && liveMatch.timestamp < endTimestamp
            
            if isInWeek {
                // Remove duplicate if exists
                matches.removeAll { $0.id == liveMatch.id }
                // Add live version
                matches.append(liveMatch)
            }
        }
        
        // Apply filters
        matches = applyFilters(to: matches)
        
        // Sort chronologically
        return matches.sorted { $0.timestamp < $1.timestamp }
    }
    
    
    private func groupMatchesByDate(_ matches: [Match]) -> [(date: Date, fixtures: [Match])] {
        let grouped = Dictionary(grouping: matches) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        
        return grouped.map { (date: $0.key, fixtures: $0.value.sorted { $0.timestamp < $1.timestamp }) }
            .sorted { $0.date < $1.date }
    }
    
    private func loadUserProfile() async {
        do {
            guard let userId = EnhancedFirebaseManager.shared.currentUserId else { return }
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                await MainActor.run {
                    self.userProfile = profile
                    print("✅ GamesTab: Profile loaded for filtering")
                }
            }
        } catch {
            print("❌ GamesTab: Failed to load profile: \(error)")
        }
    }
    
    private func loadInitialData() async {
        do {
            let matches = try await FirebaseMatchService.shared.fetchAllLeaguesMatches()
            
            print("📅 GamesTab: Total matches loaded: \(matches.count)")
            
            // DEBUG: Check date range
            let startTs = Int(currentDateRangeStart.timeIntervalSince1970)
            let endTs = Int(currentDateRangeEnd.timeIntervalSince1970)
            print("📅 GamesTab: Current date range: \(currentDateRangeStart) to \(currentDateRangeEnd)")
            print("📅 GamesTab: Timestamp range: \(startTs) to \(endTs)")
            
            // DEBUG: Show matches in current date range
            let matchesInRange = matches.filter { $0.timestamp >= startTs && $0.timestamp < endTs }
            print("📅 GamesTab: Matches in date range: \(matchesInRange.count)")
            
            // DEBUG: Show sample of all match timestamps
            if let firstMatch = matches.first, let lastMatch = matches.last {
                print("📅 GamesTab: First match timestamp: \(firstMatch.timestamp) = \(Date(timeIntervalSince1970: TimeInterval(firstMatch.timestamp)))")
                print("📅 GamesTab: Last match timestamp: \(lastMatch.timestamp) = \(Date(timeIntervalSince1970: TimeInterval(lastMatch.timestamp)))")
            }
            
            await MainActor.run {
                allMatches = matches
            }
        } catch {
            print("❌ GamesTab: Error loading matches: \(error)")
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else if calendar.isDate(date, equalTo: Date().addingTimeInterval(-86400), toGranularity: .day) {
            return "Yesterday"
        } else if calendar.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) {
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "EEEE, MMMM d"
            return formatter.string(from: date)
        }
    }
    
    // MARK: - Loading & Empty States
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading matches...")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.top)
            Spacer()
        }
    }
    
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)
            Text("Error Loading Matches")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("Try Again") {
                Task {
                    await loadInitialData()
                }
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
    }
    
    private func emptyStateView(title: String, message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 50))
                .foregroundColor(.gray)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - Apply Filters
    
    private func applyFilters(to matches: [Match]) -> [Match] {
        var filtered = matches
        
        // Apply UCL filter
        if showUCLOnly {
            filtered = filtered.filter { match in
                match.league.name.contains("Champions League") || match.league.name.contains("UCL")
            }
        }
        
        // Apply team filter
        if let teamFilter = selectedTeamFilter {
            filtered = filtered.filter { match in
                match.teams.home.name == teamFilter.name || match.teams.away.name == teamFilter.name
            }
        }
        
        // Apply league filters if any are selected
        if !selectedLeagueFilters.isEmpty {
            let selectedLeagueIds = Set(selectedLeagueFilters.map { $0.leagueId })
            filtered = filtered.filter { selectedLeagueIds.contains($0.league.id) }
        }
        
        // Apply status filters if any are selected
        if !selectedStatusFilters.isEmpty {
            filtered = filtered.filter { match in
                selectedStatusFilters.contains { statusFilter in
                    switch statusFilter {
                    case .live:
                        return match.fixture.status.isLive
                    case .fullTime:
                        return match.fixture.status.isFinished
                    }
                }
            }
        }
        
        return filtered
    }
}

// MARK: - Filter Bubble Component

struct FilterBubble: View {
    let title: String
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? Color.blue : Color(.systemGray5))
                .foregroundColor(isSelected ? .white : .primary)
                .cornerRadius(20)
        }
    }
}

// MARK: - Calendar Extension

extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        let weekday = component(.weekday, from: date)
        // weekday: 1 = Sunday, 2 = Monday, etc.
        let daysToSubtract = weekday == 1 ? 6 : weekday - 2 // Get to Monday
        return self.date(byAdding: .day, value: -daysToSubtract, to: startOfDay(for: date)) ?? date
    }
}

#Preview {
    GamesTab(viewModel: FixturesViewModel())
}

