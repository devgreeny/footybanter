//
//  CalendarFixtureCard.swift
//  Banter
//
//  Created by Noah Guarini on 11/2/25.
//

import SwiftUI

struct CalendarFixtureCard: View {
    let match: Match
    let isRivalMatch: Bool
    let rivalTeams: Set<String> // Names of rival teams in this match
    let likedTeams: Set<String> // Names of liked teams in this match
    let userTeamName: String? // User's supported team
    var onTap: (() -> Void)? = nil
    
    var body: some View {
        Button {
            onTap?()
        } label: {
            HStack(spacing: 16) {
                // Time
                VStack(alignment: .center, spacing: 4) {
                    Text(matchTime)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(width: 50)
                
                // Teams
                VStack(spacing: 8) {
                    HStack {
                        teamNameView(
                            for: match.teams.home.name,
                            isRival: rivalTeams.contains(match.teams.home.name),
                            isLikedTeam: likedTeams.contains(match.teams.home.name),
                            isUserTeam: userTeamName == match.teams.home.name
                        )
                        
                        Spacer()
                        
                        if match.fixture.status.isFinished || match.fixture.status.isLive {
                            Text("\(match.goals.home ?? 0)")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(match.goals.home ?? 0 > match.goals.away ?? 0 ? .green : .secondary)
                        }
                    }
                    
                    HStack {
                        teamNameView(
                            for: match.teams.away.name,
                            isRival: rivalTeams.contains(match.teams.away.name),
                            isLikedTeam: likedTeams.contains(match.teams.away.name),
                            isUserTeam: userTeamName == match.teams.away.name
                        )
                        
                        Spacer()
                        
                        if match.fixture.status.isFinished || match.fixture.status.isLive {
                            Text("\(match.goals.away ?? 0)")
                                .font(.subheadline)
                                .fontWeight(.bold)
                                .foregroundColor(match.goals.away ?? 0 > match.goals.home ?? 0 ? .green : .secondary)
                        }
                    }
                }
                
                // Status/Venue
                VStack(alignment: .trailing, spacing: 4) {
                    statusBadge
                }
                .frame(width: 60)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(backgroundColorFor(match: match, isRival: isRivalMatch))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(borderColorFor(match: match, isRival: isRivalMatch), lineWidth: 2)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Computed Properties
    
    private var matchTime: String {
        let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: matchDate)
    }
    
    private var statusBadge: some View {
        Group {
            if match.fixture.status.short == "HT" {
                // Show HT badge for halftime
                VStack(spacing: 2) {
                    Text("HT")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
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
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.red)
                        .cornerRadius(4)
                    
                    Text(match.displayMinute)
                        .font(.caption2)
                        .foregroundColor(.red)
                }
            } else if match.fixture.status.isFinished {
                // Show FT badge for finished matches
                VStack(spacing: 2) {
                    Text("FT")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.green)
                        .cornerRadius(4)
                    
                    LeagueLogo(logoURL: match.leagueLogo, leagueName: match.league.name, size: 20)
                }
            } else {
                // Show league logo for upcoming matches
                VStack(spacing: 2) {
                    LeagueLogo(logoURL: match.leagueLogo, leagueName: match.league.name, size: 24)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    /// Create team name view with emoji indicators for user's teams
    @ViewBuilder
    private func teamNameView(for teamName: String, isRival: Bool, isLikedTeam: Bool, isUserTeam: Bool) -> some View {
        HStack(spacing: 6) {
            // Team logo
            teamLogo(for: teamName)
            
            Text(teamName)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            
            if isUserTeam {
                Text("⭐")
                    .font(.caption)
            } else if isLikedTeam {
                Text("👍")
                    .font(.caption)
            } else if isRival {
                Text("💩")
                    .font(.caption)
            }
        }
    }
    
    @ViewBuilder
    private func teamLogo(for teamName: String) -> some View {
        if teamName == match.teams.home.name {
            TeamLogo(logoURL: match.teams.home.logo, size: 20)
        } else if teamName == match.teams.away.name {
            TeamLogo(logoURL: match.teams.away.logo, size: 20)
        }
    }
    
    /// Get background color - neutral for all matches
    private func backgroundColorFor(match: Match, isRival: Bool) -> Color {
        return Color(.systemGray6)
    }
    
    /// Get border color - neutral for all matches
    private func borderColorFor(match: Match, isRival: Bool) -> Color {
        return Color(.systemGray4)
    }
}

#Preview {
    VStack(spacing: 12) {
        CalendarFixtureCard(
            match: Match(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: "2025-11-02T15:00:00Z",
                timestamp: Int(Date().timeIntervalSince1970 + 3600),
                fixture: Fixture(
                    id: 1,
                    referee: nil,
                    timezone: "UTC",
                    date: "2025-11-02T15:00:00Z",
                    timestamp: Int(Date().timeIntervalSince1970 + 3600),
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: nil, flag: nil, season: 2025, round: "Regular Season"),
                teams: Teams(
                    home: TeamInfo(id: 61, name: "Chelsea", logo: nil, winner: nil),
                    away: TeamInfo(id: 57, name: "Arsenal", logo: nil, winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            isRivalMatch: true,
            rivalTeams: ["Chelsea"],
            likedTeams: [],
            userTeamName: "Arsenal"
        )
        
        CalendarFixtureCard(
            match: Match(
                id: 2,
                referee: nil,
                timezone: "UTC",
                date: "2025-11-02T17:30:00Z",
                timestamp: Int(Date().timeIntervalSince1970 + 7200),
                fixture: Fixture(
                    id: 2,
                    referee: nil,
                    timezone: "UTC",
                    date: "2025-11-02T17:30:00Z",
                    timestamp: Int(Date().timeIntervalSince1970 + 7200),
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: nil, flag: nil, season: 2025, round: "Regular Season"),
                teams: Teams(
                    home: TeamInfo(id: 64, name: "Liverpool", logo: nil, winner: nil),
                    away: TeamInfo(id: 65, name: "Man City", logo: nil, winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            isRivalMatch: false,
            rivalTeams: [],
            likedTeams: ["Liverpool"],
            userTeamName: nil
        )
    }
    .padding()
}



