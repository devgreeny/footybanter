//
//  FixtureCard.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI

struct FixtureCard: View {
    let match: Match
    let opponent: String
    let isHome: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            // Time or Status
            VStack(spacing: 4) {
                if match.fixture.status.isLive {
                    Text("LIVE")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.red)
                        .cornerRadius(6)
                    
                    Text(match.displayMinute)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } else if match.fixture.status.isFinished {
                    Text("FT")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                } else {
                    Text(matchTime)
                        .font(.system(.caption, design: .rounded))
                        .fontWeight(.medium)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(width: 50)
            
            // Match Details
            VStack(alignment: .leading, spacing: 6) {
                // Teams
                HStack(spacing: 8) {
                    Text(matchDescription)
                        .font(.system(.body, design: .rounded))
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    // Score if available
                    if let homeScore = match.goals.home, let awayScore = match.goals.away {
                        Text("\(homeScore) - \(awayScore)")
                            .font(.system(.title3, design: .rounded))
                            .fontWeight(.bold)
                    }
                }
                
                // Venue
                HStack(spacing: 4) {
                    Image(systemName: isHome ? "house.fill" : "airplane")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    
                    Text(isHome ? "Home" : "Away")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text(match.league.name)
                        .font(.caption)
                        .foregroundColor(match.competitionColor)
                        .fontWeight(.medium)
                }
            }
            
            // Chevron
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(match.competitionColor.opacity(0.05))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(match.competitionColor.opacity(0.2), lineWidth: 1)
        )
    }
    
    private var matchDescription: String {
        // English football convention: Home team listed first
        return "\(match.teams.home.name) vs \(match.teams.away.name)"
    }
    
    private var matchTime: String {
        let date = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

#Preview {
    VStack(spacing: 12) {
        FixtureCard(
            match: Match(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: "2024-11-02T15:00:00Z",
                timestamp: Int(Date().addingTimeInterval(86400).timeIntervalSince1970),
                fixture: Fixture(
                    id: 1,
                    referee: nil,
                    timezone: nil,
                    date: nil,
                    timestamp: nil,
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(
                    id: 39,
                    name: "Premier League",
                    country: "England",
                    logo: nil,
                    flag: nil,
                    season: 2024,
                    round: "Regular Season - 11"
                ),
                teams: Teams(
                    home: TeamInfo(id: 49, name: "Chelsea", logo: nil, winner: nil),
                    away: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            opponent: "Arsenal",
            isHome: true
        )
        
        FixtureCard(
            match: Match(
                id: 2,
                referee: nil,
                timezone: "UTC",
                date: "2024-11-06T20:00:00Z",
                timestamp: Int(Date().addingTimeInterval(86400 * 5).timeIntervalSince1970),
                fixture: Fixture(
                    id: 2,
                    referee: nil,
                    timezone: nil,
                    date: nil,
                    timestamp: nil,
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(
                    id: 39,
                    name: "Premier League",
                    country: "England",
                    logo: nil,
                    flag: nil,
                    season: 2024,
                    round: "Regular Season - 12"
                ),
                teams: Teams(
                    home: TeamInfo(id: 40, name: "Liverpool", logo: nil, winner: nil),
                    away: TeamInfo(id: 49, name: "Chelsea", logo: nil, winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            opponent: "Liverpool",
            isHome: false
        )
    }
    .padding()
}

