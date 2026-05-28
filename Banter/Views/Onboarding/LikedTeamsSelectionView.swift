//
//  LikedTeamsSelectionView.swift
//  Banter
//
//  Multi-select view for teams user likes
//

import SwiftUI

struct LikedTeamsSelectionView: View {
    @Binding var selectedTeams: [LikedTeam]
    let mainTeam: SelectedTeam?
    
    @State private var searchText = ""
    @State private var leagueTeams: [LeagueTeams] = []
    @State private var isLoading = true
    @State private var expandedLeagues: Set<Int> = []
    
    private var filteredLeagueTeams: [LeagueTeams] {
        let leagues = leagueTeams.compactMap { league -> LeagueTeams? in
            // Filter out the main team
            let availableTeams = league.teams.filter { team in
                team.id != mainTeam?.id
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
                Text("Teams You Like")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Select other teams you follow")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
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
                    if !selectedTeams.isEmpty {
                        Section {
                            Button("Clear All (\(selectedTeams.count) selected)") {
                                selectedTeams.removeAll()
                            }
                            .foregroundColor(.red)
                        }
                    }
                    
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
                                    toggleTeamSelection(team)
                                } label: {
                                    HStack(spacing: 12) {
                                        // Team logo
                                        TeamLogo(logoURL: team.logo, size: 32)
                                        
                                        // Team name
                                        Text(team.name)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        // Checkbox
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
            await loadTeams()
        }
    }
    
    private func toggleTeamSelection(_ team: Team) {
        if let index = selectedTeams.firstIndex(where: { $0.id == team.id }) {
            selectedTeams.remove(at: index)
        } else {
            selectedTeams.append(LikedTeam(id: team.id, name: team.name))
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
    LikedTeamsSelectionView(
        selectedTeams: .constant([]),
        mainTeam: SelectedTeam(id: 42, name: "Arsenal")
    )
}
