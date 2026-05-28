//
//  FixturesViewModel.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import Foundation
import Combine

@MainActor
class FixturesViewModel: ObservableObject {
    @Published var fixtures: [Match] = []
    @Published var remainingFixtures: [Match] = []
    @Published var weekFixtures: [Match] = []
    @Published var allGamesFixtures: [Match] = []
    @Published var hatewatchFixtures: [Match] = []
    @Published var matchesByDate: [Date: [Match]] = [:]
    @Published var selectedTeam: PremierLeagueTeam
    @Published var isLoading = false
    @Published var isLoadingWeek = false
    @Published var isLoadingAllGames = false
    @Published var isLoadingHatewatches = false
    @Published var errorMessage: String?
    
    private let firebaseMatchService = FirebaseMatchService.shared
    private let rivalManager = RivalManager.shared
    
    // All match data now comes from Firebase - direct API calls removed
    
    init() {
        // Load user's selected team from preferences instead of hardcoding Chelsea
        self.selectedTeam = UserPreferences.shared.selectedTeam ?? PremierLeagueTeams.allTeams[0]
    }
    
    // Helper to wait for Firebase authentication
    private func waitForAuth() async {
        // Wait for Firebase Auth to complete (max 3 seconds)
        var attempts = 0
        while !FirebaseManager.shared.isAuthenticated() && attempts < 30 {
            try? await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
            attempts += 1
        }
        if FirebaseManager.shared.isAuthenticated() {
            print("✅ Firebase authenticated, proceeding with query")
        } else {
            print("⚠️ Firebase auth timeout, will retry")
        }
    }
    
    var upcomingFixtures: [Match] {
        let now = Date()
        return fixtures.filter { match in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return matchDate >= now && !match.fixture.status.isFinished
        }.sorted { match1, match2 in
            match1.timestamp < match2.timestamp
        }
    }
    
    var fixturesByDate: [(date: Date, fixtures: [Match])] {
        let grouped = Dictionary(grouping: remainingFixtures) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, fixtures: $0.value) }
    }
    
    var weekFixturesByDate: [(date: Date, fixtures: [Match])] {
        let grouped = Dictionary(grouping: weekFixtures) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, fixtures: $0.value) }
    }
    
    var allGamesFixturesByDate: [(date: Date, fixtures: [Match])] {
        let grouped = Dictionary(grouping: allGamesFixtures) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, fixtures: $0.value) }
    }
    
    var hatewatchFixturesByDate: [(date: Date, fixtures: [Match])] {
        let grouped = Dictionary(grouping: hatewatchFixtures) { match -> Date in
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            return Calendar.current.startOfDay(for: matchDate)
        }
        
        return grouped.sorted { $0.key < $1.key }.map { (date: $0.key, fixtures: $0.value) }
    }
    
    // API key is now automatically loaded from APISecrets in the service
    func setAPIKey(_ key: String) {
        // No-op: API key is now managed by APISecrets
    }
    
    func selectTeam(_ team: PremierLeagueTeam) {
        selectedTeam = team
        UserPreferences.shared.selectedTeam = team
        print("✅ Team updated to: \(team.name)")
        Task {
            await fetchRemainingSeasonFixtures()
        }
    }
    
    func fetchFixtures() async {
        isLoading = true
        errorMessage = nil
        
        // Fetching fixtures for selected team
        
        do {
            // Fetch from Firebase only
            let matches = try await firebaseMatchService.fetchTeamFixtures(teamId: selectedTeam.id, days: 14)
            fixtures = matches
            
            
            isLoading = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoading = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoading = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    func refresh() async {
        await fetchFixtures()
    }
    
    // MARK: - Remaining Season Fixtures
    
    func fetchRemainingSeasonFixtures() async {
        // Wait for Firebase auth before querying
        await waitForAuth()
        
        isLoading = true
        errorMessage = nil
        
        
        do {
            // Fetch from Firebase only
            let matches = try await firebaseMatchService.fetchRemainingSeasonFixtures(teamId: selectedTeam.id)
            
            
            remainingFixtures = matches
            
            isLoading = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoading = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoading = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    // MARK: - Current Week All Fixtures
    
    func fetchCurrentWeekFixtures() async {
        isLoadingWeek = true
        errorMessage = nil
        
        do {
            // Fetch from Firebase only - calculate current week range
            let today = Date()
            let calendar = Calendar.current
            let weekday = calendar.component(.weekday, from: today)
            let daysToMonday = (weekday == 1) ? -6 : (2 - weekday)
            let startOfWeek = calendar.date(byAdding: .day, value: daysToMonday, to: today) ?? today
            let endOfWeek = calendar.date(byAdding: .day, value: 6, to: startOfWeek) ?? today
            
            let matches = try await firebaseMatchService.fetchMatchesInDateRange(startDate: startOfWeek, endDate: endOfWeek)
            weekFixtures = matches
            
            isLoadingWeek = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoadingWeek = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoadingWeek = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    // MARK: - All Games Fixtures
    
    func fetchAllGamesFixtures(days: Int = 14) async {
        // Wait for Firebase auth before querying
        await waitForAuth()
        
        isLoadingAllGames = true
        errorMessage = nil
        
        
        do {
            // Fetch from Firebase only
            let matches = try await firebaseMatchService.fetchUpcomingFixtures(days: days)
            allGamesFixtures = matches
            
            isLoadingAllGames = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoadingAllGames = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoadingAllGames = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    // MARK: - Hatewatch Fixtures
    
    func fetchHatewatchFixtures(days: Int = 14) async {
        // Wait for Firebase auth before querying
        await waitForAuth()
        
        isLoadingHatewatches = true
        errorMessage = nil
        
        
        do {
            // Get rival team names
            let autoRivals = rivalManager.getRivals(for: selectedTeam.name)
            let customRivals = UserPreferences.shared.customRivals
            let allRivals = Set(autoRivals + customRivals)
            
            
            // Get rival team IDs
            let rivalTeamIds = PremierLeagueTeams.allTeams
                .filter { team in
                    allRivals.contains(team.name) || 
                    allRivals.contains { rival in
                        team.name.localizedCaseInsensitiveContains(rival) ||
                        rival.localizedCaseInsensitiveContains(team.name)
                    }
                }
                .map { $0.id }
            
            
            // Fetch fixtures for rival teams from Firebase only
            let matches = try await firebaseMatchService.fetchMultipleTeamsFixtures(teamIds: rivalTeamIds, days: days)
            hatewatchFixtures = matches
            
            isLoadingHatewatches = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoadingHatewatches = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoadingHatewatches = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    func getOpponent(for match: Match) -> (name: String, isHome: Bool) {
        // Compare by team ID instead of name to handle name variations
        // e.g., "Manchester United" vs "Manchester United FC"
        if match.teams.home.id == selectedTeam.id {
            return (match.teams.away.name, true)
        } else {
            return (match.teams.home.name, false)
        }
    }
    
    // MARK: - Helper Methods
    
    func isRivalMatch(_ match: Match) -> Bool {
        let autoRivals = rivalManager.getRivals(for: selectedTeam.name)
        let customRivals = UserPreferences.shared.customRivals
        let allRivals = Set(autoRivals + customRivals)
        
        return allRivals.contains(match.teams.home.name) || allRivals.contains(match.teams.away.name)
    }
    
    /// Get the set of rival team names in a given match
    func getRivalTeamsInMatch(_ match: Match) -> Set<String> {
        let autoRivals = rivalManager.getRivals(for: selectedTeam.name)
        let customRivals = UserPreferences.shared.customRivals
        let allRivals = Set(autoRivals + customRivals)
        
        var rivalTeamsInMatch = Set<String>()
        if allRivals.contains(match.teams.home.name) {
            rivalTeamsInMatch.insert(match.teams.home.name)
        }
        if allRivals.contains(match.teams.away.name) {
            rivalTeamsInMatch.insert(match.teams.away.name)
        }
        
        return rivalTeamsInMatch
    }
    
    // MARK: - Date Grouping Methods
    
    /// Groups matches by date for calendar heatmap
    func groupMatchesByDate(_ matches: [Match]) -> [Date: [Match]] {
        let calendar = Calendar.current
        var grouped: [Date: [Match]] = [:]
        
        for match in matches {
            let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            let dayStart = calendar.startOfDay(for: matchDate)
            
            if grouped[dayStart] == nil {
                grouped[dayStart] = []
            }
            grouped[dayStart]?.append(match)
        }
        
        return grouped
    }
    
    /// Fetch full season fixtures for calendar heatmap (including past and future games)
    /// Only fetches matches involving the user's team or rivals
    func fetchFullSeasonFixtures() async {
        // Wait for Firebase auth before querying
        await waitForAuth()
        
        isLoadingAllGames = true
        errorMessage = nil
        
        
        do {
            // Get user's team + rival team IDs
            let autoRivals = rivalManager.getRivals(for: selectedTeam.name)
            let customRivals = UserPreferences.shared.customRivals
            let allRivalNames = Set(autoRivals + customRivals)
            
            // Convert rival names to team IDs
            let rivalTeamIds = PremierLeagueTeams.allTeams
                .filter { team in
                    allRivalNames.contains(team.name) ||
                    allRivalNames.contains { rival in
                        team.name.localizedCaseInsensitiveContains(rival) ||
                        rival.localizedCaseInsensitiveContains(team.name)
                    }
                }
                .map { $0.id }
            
            // Combine user's team + rivals
            let relevantTeamIds = [selectedTeam.id] + rivalTeamIds
            
            // Fetch only matches involving these teams from Firebase
            let allMatches = try await firebaseMatchService.fetchFullSeasonMatches(teamIds: relevantTeamIds)
            
            // Update both allGamesFixtures and matchesByDate
            allGamesFixtures = allMatches.sorted { $0.timestamp < $1.timestamp }
            
            // Group by date for heatmap
            matchesByDate = groupMatchesByDate(allMatches)
            
            
            isLoadingAllGames = false
        } catch let error as NetworkError {
            errorMessage = error.errorDescription
            isLoadingAllGames = false
            print("❌ Network Error: \(error.errorDescription ?? "Unknown error")")
        } catch {
            errorMessage = "Unexpected error: \(error.localizedDescription)"
            isLoadingAllGames = false
            print("❌ Unexpected error: \(error)")
        }
    }
    
    /// Get matches for a specific date
    func getMatchesForDate(_ date: Date) -> [Match] {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: date)
        return matchesByDate[dayStart] ?? []
    }
}

