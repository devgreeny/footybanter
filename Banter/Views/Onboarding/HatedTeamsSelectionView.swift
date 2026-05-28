//
//  HatedTeamsSelectionView.swift
//  Banter
//
//  Hated teams selection with smart recommendations from standings
//

import SwiftUI

struct SmartRecommendation: Identifiable {
    let id: Int
    let team: Team
    let reason: String
}

struct HatedTeamsSelectionView: View {
    @Binding var selectedTeams: [HatedTeam]
    let mainTeam: SelectedTeam?
    let likedTeams: [LikedTeam]
    
    @State private var searchText = ""
    @State private var leagueTeams: [LeagueTeams] = []
    @State private var smartRecommendations: [SmartRecommendation] = []
    @State private var isLoading = true
    @State private var expandedLeagues: Set<Int> = []
    
    private var filteredLeagueTeams: [LeagueTeams] {
        let likedTeamIds = likedTeams.map { $0.id }
        let smartRecIds = smartRecommendations.map { $0.id }
        
        let leagues = leagueTeams.compactMap { league -> LeagueTeams? in
            // Filter out main team, liked teams, and smart recommendations
            let availableTeams = league.teams.filter { team in
                team.id != mainTeam?.id &&
                !likedTeamIds.contains(team.id) &&
                !smartRecIds.contains(team.id)
            }
            
            // If searching, filter by search text
            let filteredTeams = searchText.isEmpty ? availableTeams : availableTeams.filter { team in
                team.name.localizedCaseInsensitiveContains(searchText)
            }
            
            return filteredTeams.isEmpty ? nil : LeagueTeams(
                leagueId: league.leagueId,
                leagueName: league.leagueName,
                leagueLogo: league.leagueLogo,
                teams: filteredTeams
            )
        }
        
        return leagues
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Text("Teams You Hate")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Select teams you love to see lose")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)
            .padding(.horizontal)
            
            // Team list
            if isLoading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                List {
                    // Smart Recommendations Section
                    if !smartRecommendations.isEmpty {
                        Section {
                            ForEach(smartRecommendations) { smartRec in
                                Button {
                                    toggleTeamSelection(smartRec.team, isSmartRec: true)
                                } label: {
                                    HStack(spacing: 16) {
                                        // Team logo
                                        TeamLogo(logoURL: smartRec.team.logo, size: 32)
                                        
                                        // Team name and reason
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(smartRec.team.name)
                                                .foregroundColor(.primary)
                                                .font(.body)
                                            
                                            Text(smartRec.reason)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        // Add button or checkmark
                                        if selectedTeams.contains(where: { $0.id == smartRec.team.id }) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.blue)
                                        } else {
                                            Text("Add")
                                                .font(.subheadline)
                                                .foregroundColor(.blue)
                                        }
                                    }
                                }
                            }
                        } header: {
                            Text("Suggested Rivals")
                        } footer: {
                            Text("Based on derby matches and current league standings")
                        }
                    }
                    
                    // All Teams Section (by league)
                    ForEach(filteredLeagueTeams, id: \.leagueId) { league in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedLeagues.contains(league.leagueId) || !searchText.isEmpty },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedLeagues.insert(league.leagueId)
                                    } else {
                                        expandedLeagues.remove(league.leagueId)
                                    }
                                }
                            )
                        ) {
                            ForEach(league.teams) { team in
                                Button {
                                    toggleTeamSelection(team, isSmartRec: false)
                                } label: {
                                    HStack(spacing: 12) {
                                        // Team logo
                                        TeamLogo(logoURL: team.logo, size: 32)
                                        
                                        // Team name
                                        Text(team.name)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        // Checkmark
                                        if selectedTeams.contains(where: { $0.id == team.id }) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.blue)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        } label: {
                            HStack(spacing: 12) {
                                // League logo
                                LeagueLogo(logoURL: league.leagueLogo, size: 28)
                                
                                Text(league.leagueName)
                                    .font(.headline)
                                
                                Spacer()
                                
                                Text("\(league.teams.count) teams")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search teams...")
            }
        }
        .task {
            await loadTeamsAndRecommendations()
        }
    }
    
    private func toggleTeamSelection(_ team: Team, isSmartRec: Bool) {
        if let index = selectedTeams.firstIndex(where: { $0.id == team.id }) {
            selectedTeams.remove(at: index)
        } else {
            selectedTeams.append(HatedTeam(id: team.id, name: team.name, smartRec: isSmartRec))
        }
    }
    
    private func loadTeamsAndRecommendations() async {
        // Load all leagues from MultiLeagueTeams
        leagueTeams = MultiLeagueTeams.leagues
        
        if let mainTeam = mainTeam {
            await loadSmartRecommendations(for: mainTeam)
        }
        
        isLoading = false
    }
    
    private func loadSmartRecommendations(for mainTeam: SelectedTeam) async {
        print("🎯 Loading smart recs for: \(mainTeam.name) (ID: \(mainTeam.id))")
        var recommendations: [(teamId: Int, reason: String)] = []
        
        // Determine the league for this team
        guard let teamLeagueId = MultiLeagueTeams.leagueId(forTeamId: mainTeam.id),
              let teamLeagueName = MultiLeagueTeams.leagueName(forTeamId: mainTeam.id) else {
            print("   ⚠️ Could not determine league for team")
            return
        }
        
        print("   Team league: \(teamLeagueName) (ID: \(teamLeagueId))")
        
        // Get all teams as a flat list for ID lookups
        let allTeams = MultiLeagueTeams.allTeams()
        
        // 1. Get derby rivals using DerbyManager
        let derbyRivals = DerbyManager.getDerbyRivals(
            for: mainTeam.name,
            in: teamLeagueName
        )
        print("   Derby rivals: \(derbyRivals)")
        
        for rivalName in derbyRivals {
            if let team = allTeams.first(where: { $0.name == rivalName }) {
                recommendations.append((team.id, "Derby rival"))
                print("   Added derby rival: \(rivalName) (ID: \(team.id))")
            }
        }
        
        // 2. Get teams from same race (from standings)
        do {
            if let standings = try await EnhancedFirebaseManager.shared.fetchLeagueStandings(leagueId: teamLeagueId) {
                print("   📊 Standings fetched for \(teamLeagueName)")
                print("   Title race: \(standings.titleRace)")
                print("   Top 4 race: \(standings.topFourRace)")
                print("   Relegation: \(standings.relegationBattle)")
                
                // Determine which race the team is in
                let inTitleRace = standings.titleRace.contains(mainTeam.id)
                let inTopFour = standings.topFourRace.contains(mainTeam.id)
                let inRelegation = standings.relegationBattle.contains(mainTeam.id)
                
                let derbyIds = recommendations.map { $0.teamId }
                
                // Add teams from the same race with appropriate reason
                if inTitleRace {
                    for rivalId in standings.titleRace where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Title race competitor"))
                    }
                } else if inTopFour {
                    for rivalId in standings.topFourRace where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Top 4 race competitor"))
                    }
                } else if inRelegation {
                    for rivalId in standings.relegationBattle where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Relegation battle"))
                    }
                }
                
                print("   Smart rivals (total): \(recommendations.count)")
            }
        } catch {
            print("❌ Failed to fetch standings for smart recommendations: \(error)")
        }
        
        // Filter out liked teams from recommendations
        let likedTeamIds = likedTeams.map { $0.id }
        recommendations = recommendations.filter { !likedTeamIds.contains($0.teamId) }
        
        // Convert to SmartRecommendation objects
        smartRecommendations = recommendations.compactMap { rec in
            guard let team = allTeams.first(where: { $0.id == rec.teamId }) else { return nil }
            return SmartRecommendation(id: rec.teamId, team: team, reason: rec.reason)
        }
        print("   ✅ Final smart recommendations: \(smartRecommendations.map { $0.team.name })")
    }
}

// MARK: - Preview

#Preview {
    HatedTeamsSelectionView(
        selectedTeams: .constant([]),
        mainTeam: SelectedTeam(id: 42, name: "Arsenal"),
        likedTeams: []
    )
}
