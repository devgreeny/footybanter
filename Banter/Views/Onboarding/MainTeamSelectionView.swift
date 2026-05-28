//
//  MainTeamSelectionView.swift
//  Banter
//
//  Main team selection view (only one team can be selected)
//

import SwiftUI

struct MainTeamSelectionView: View {
    @Binding var selectedTeam: SelectedTeam?
    
    @State private var searchText = ""
    @State private var leagueTeams: [LeagueTeams] = []
    @State private var isLoading = true
    @State private var expandedLeagues: Set<Int> = []
    
    private var filteredLeagueTeams: [LeagueTeams] {
        if searchText.isEmpty {
            return leagueTeams
        } else {
            // Filter teams within each league based on search
            return leagueTeams.compactMap { league in
                let filteredTeams = league.teams.filter { team in
                    team.name.localizedCaseInsensitiveContains(searchText)
                }
                return filteredTeams.isEmpty ? nil : LeagueTeams(
                    leagueId: league.leagueId,
                    leagueName: league.leagueName,
                    leagueLogo: league.leagueLogo,
                    teams: filteredTeams
                )
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Text("Pick Your Main Team")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("You can only have one")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)
            .padding(.horizontal)
            
            // Team list grouped by league
            if isLoading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                List {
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
                                    selectedTeam = SelectedTeam(
                                        id: team.id,
                                        name: team.name,
                                        emoji: "⭐"
                                    )
                                } label: {
                                    HStack(spacing: 12) {
                                        // Team logo
                                        TeamLogo(logoURL: team.logo, size: 32)
                                        
                                        // Team name
                                        Text(team.name)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        // Selected indicator
                                        if selectedTeam?.id == team.id {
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
            await loadTeams()
        }
    }
    
    private func loadTeams() async {
        // Load all leagues from MultiLeagueTeams
        leagueTeams = MultiLeagueTeams.leagues
        isLoading = false
    }
}

// MARK: - Preview

#Preview {
    MainTeamSelectionView(selectedTeam: .constant(nil))
}
