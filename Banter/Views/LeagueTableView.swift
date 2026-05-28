//
//  LeagueTableView.swift
//  Banter
//
//  Created by AI Assistant
//

import SwiftUI

struct LeagueTableView: View {
    @State private var standings: [TeamStanding] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if isLoading {
                    loadingView
                } else if let error = errorMessage {
                    errorView(message: error)
                } else if standings.isEmpty {
                    emptyStateView
                } else {
                    tableView
                }
            }
        }
        .task {
            await loadStandings()
        }
    }
    
    // MARK: - Table View
    
    private var tableView: some View {
        VStack(spacing: 0) {
            // Header
            tableHeader
            
            Divider()
            
            // Rows
            ForEach(standings) { standing in
                standingRow(standing)
                Divider()
            }
        }
        .background(Color(.systemBackground))
    }
    
    private var tableHeader: some View {
        HStack(spacing: 0) {
            Text("#")
                .frame(width: 30)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("Team")
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("P")
                .frame(width: 30)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("W")
                .frame(width: 30)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("D")
                .frame(width: 30)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("L")
                .frame(width: 30)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("GF")
                .frame(width: 35)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("GA")
                .frame(width: 35)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("GD")
                .frame(width: 35)
                .font(.caption)
                .fontWeight(.bold)
            
            Text("Pts")
                .frame(width: 40)
                .font(.caption)
                .fontWeight(.bold)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemGray6))
    }
    
    private func standingRow(_ standing: TeamStanding) -> some View {
        HStack(spacing: 0) {
            Text("\(standing.rank)")
                .frame(width: 30)
                .font(.subheadline)
                .fontWeight(isUserTeam(standing) ? .bold : .regular)
            
            Text(standing.teamName)
                .frame(maxWidth: .infinity, alignment: .leading)
                .font(.subheadline)
                .fontWeight(isUserTeam(standing) ? .bold : .regular)
                .lineLimit(1)
            
            Text("\(standing.played)")
                .frame(width: 30)
                .font(.subheadline)
            
            Text("\(standing.won)")
                .frame(width: 30)
                .font(.subheadline)
            
            Text("\(standing.drawn)")
                .frame(width: 30)
                .font(.subheadline)
            
            Text("\(standing.lost)")
                .frame(width: 30)
                .font(.subheadline)
            
            Text("\(standing.goalsFor)")
                .frame(width: 35)
                .font(.subheadline)
            
            Text("\(standing.goalsAgainst)")
                .frame(width: 35)
                .font(.subheadline)
            
            Text(standing.goalDifference > 0 ? "+\(standing.goalDifference)" : "\(standing.goalDifference)")
                .frame(width: 35)
                .font(.subheadline)
                .foregroundColor(standing.goalDifference > 0 ? .green : (standing.goalDifference < 0 ? .red : .secondary))
            
            Text("\(standing.points)")
                .frame(width: 40)
                .font(.subheadline)
                .fontWeight(.bold)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isUserTeam(standing) ? Color.blue.opacity(0.1) : Color.clear)
    }
    
    // MARK: - Helper Methods
    
    private func isUserTeam(_ standing: TeamStanding) -> Bool {
        if let userTeam = UserPreferences.shared.selectedTeam {
            return standing.teamName == userTeam.name
        }
        return false
    }
    
    private func loadStandings() async {
        isLoading = true
        errorMessage = nil
        
        // TODO: Implement actual standings fetch
        // For now, create mock data
        standings = createMockStandings()
        isLoading = false
    }
    
    private func createMockStandings() -> [TeamStanding] {
        // Mock Premier League standings for demonstration
        return [
            TeamStanding(rank: 1, teamId: 40, teamName: "Liverpool", played: 12, won: 10, drawn: 1, lost: 1, goalsFor: 24, goalsAgainst: 6, goalDifference: 18, points: 31),
            TeamStanding(rank: 2, teamId: 42, teamName: "Arsenal", played: 12, won: 9, drawn: 2, lost: 1, goalsFor: 29, goalsAgainst: 12, goalDifference: 17, points: 29),
            TeamStanding(rank: 3, teamId: 50, teamName: "Manchester City", played: 12, won: 8, drawn: 3, lost: 1, goalsFor: 25, goalsAgainst: 10, goalDifference: 15, points: 27),
            TeamStanding(rank: 4, teamId: 49, teamName: "Chelsea", played: 12, won: 7, drawn: 4, lost: 1, goalsFor: 23, goalsAgainst: 11, goalDifference: 12, points: 25),
            TeamStanding(rank: 5, teamId: 33, teamName: "Manchester United", played: 12, won: 6, drawn: 4, lost: 2, goalsFor: 19, goalsAgainst: 13, goalDifference: 6, points: 22),
        ]
    }
    
    // MARK: - Loading & Error States
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading standings...")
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
            Text("Error Loading Standings")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Button("Try Again") {
                Task {
                    await loadStandings()
                }
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "chart.bar")
                .font(.system(size: 50))
                .foregroundColor(.gray)
            Text("No Standings Available")
                .font(.headline)
            Text("League table data is not available")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            Spacer()
        }
    }
}

#Preview {
    LeagueTableView()
}

