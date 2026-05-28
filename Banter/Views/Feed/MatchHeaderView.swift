//
//  MatchHeaderView.swift
//  Banter
//
//  Header component for match in banter feed
//

import SwiftUI

struct MatchHeaderView: View {
    let match: Match
    let userProfile: EnhancedUserProfile?
    var isExpanded: Bool = true
    
    private var mainTeamName: String? {
        userProfile?.mainTeam.name
    }
    
    private var likedTeamNames: [String] {
        userProfile?.likedTeams.map { $0.name } ?? []
    }
    
    private var hatedTeamNames: [String] {
        userProfile?.hatedTeams.map { $0.name } ?? []
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Main match info
            HStack(spacing: 12) {
                // Home Team (with logo and emoji)
                HStack(spacing: 8) {
                    TeamLogo(logoURL: match.teams.home.logo, size: 32)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(match.teams.home.name)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        
                        teamEmoji(for: match.teams.home.name)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                Spacer()
                
                // Score or VS
                VStack(spacing: 4) {
                    if match.fixture.status.isFinished || match.fixture.status.isLive {
                        HStack(spacing: 8) {
                            Text("\(match.goals.home ?? 0)")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Text("-")
                                .font(.title3)
                                .foregroundColor(.secondary)
                            
                            Text("\(match.goals.away ?? 0)")
                                .font(.title2)
                                .fontWeight(.bold)
                        }
                    } else {
                        Text("vs")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    // Status badge
                    statusBadge
                }
                
                Spacer()
                
                // Away Team (with logo and emoji)
                HStack(spacing: 8) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(match.teams.away.name)
                            .font(.headline)
                            .fontWeight(.semibold)
                            .lineLimit(1)
                        
                        teamEmoji(for: match.teams.away.name)
                    }
                    
                    TeamLogo(logoURL: match.teams.away.logo, size: 32)
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            
            // Bottom row: League logo (centered) and chevron (bottom right)
            ZStack {
                // Centered league logo
                HStack {
                    Spacer()
                    LeagueLogo(logoURL: match.leagueLogo, leagueName: match.league.name, size: 28)
                    Spacer()
                }
                
                // Chevron indicator (bottom right)
                HStack {
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Helper Views
    
    @ViewBuilder
    private func teamEmoji(for teamName: String) -> some View {
        if teamName == mainTeamName {
            Text("⭐")
                .font(.caption2)
        } else if likedTeamNames.contains(teamName) {
            Text("👍")
                .font(.caption2)
        } else if hatedTeamNames.contains(teamName) {
            Text("💩")
                .font(.caption2)
        } else {
            EmptyView()
        }
    }
    
    private var statusBadge: some View {
        Group {
            if match.fixture.status.short == "HT" {
                VStack(spacing: 2) {
                    Text("HT")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.orange)
                        .cornerRadius(4)
                    
                    Text("45'")
                        .font(.caption2)
                        .foregroundColor(.orange)
                }
            } else if match.fixture.status.isLive {
                VStack(spacing: 2) {
                    Text("LIVE")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.red)
                        .cornerRadius(4)
                    
                    Text(match.displayMinute)
                        .font(.caption2)
                        .foregroundColor(.red)
                }
            } else if match.fixture.status.isFinished {
                Text("FT")
                    .font(.caption2)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 12) {
        MatchHeaderView(
            match: Match(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: "2025-11-20T15:00:00Z",
                timestamp: Int(Date().timeIntervalSince1970),
                fixture: Fixture(
                    id: 1,
                    referee: nil,
                    timezone: "UTC",
                    date: "2025-11-20T15:00:00Z",
                    timestamp: Int(Date().timeIntervalSince1970),
                    status: MatchStatus(long: "Match Finished", short: "FT", elapsed: 90)
                ),
                league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: nil, flag: nil, season: 2025, round: "Regular Season"),
                teams: Teams(
                    home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: true),
                    away: TeamInfo(id: 47, name: "Tottenham", logo: nil, winner: false)
                ),
                goals: Goals(home: 3, away: 1),
                score: Score(
                    halftime: Goals(home: 2, away: 0),
                    fulltime: Goals(home: 3, away: 1),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            userProfile: nil,
            isExpanded: true
        )
        .padding()
    }
}

