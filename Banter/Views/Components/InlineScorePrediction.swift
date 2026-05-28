//
//  InlineScorePrediction.swift
//  Banter
//
//  Compact inline score prediction component for the posting screen
//

import SwiftUI

struct InlineScorePrediction: View {
    let match: Match
    @Binding var homeScore: Int
    @Binding var awayScore: Int
    
    var body: some View {
        HStack(spacing: 12) {
            // Home team logo
            TeamLogo(logoURL: match.teams.home.logo, size: 36)
            
            // Home score picker
            scoreControls(score: $homeScore)
            
            // Dash separator
            Text("-")
                .font(.system(size: 24, weight: .bold))
                .foregroundColor(.white.opacity(0.6))
            
            // Away score picker
            scoreControls(score: $awayScore)
            
            // Away team logo
            TeamLogo(logoURL: match.teams.away.logo, size: 36)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.4))
        .cornerRadius(12)
    }
    
    private func scoreControls(score: Binding<Int>) -> some View {
        HStack(spacing: 6) {
            // Minus button
            Button {
                if score.wrappedValue > 0 {
                    score.wrappedValue -= 1
                }
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(score.wrappedValue > 0 ? .white : .white.opacity(0.3))
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(6)
            }
            .disabled(score.wrappedValue == 0)
            
            // Score display
            Text("\(score.wrappedValue)")
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 36)
            
            // Plus button
            Button {
                if score.wrappedValue < 9 {
                    score.wrappedValue += 1
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(score.wrappedValue < 9 ? .white : .white.opacity(0.3))
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.2))
                    .cornerRadius(6)
            }
            .disabled(score.wrappedValue >= 9)
        }
    }
}

// MARK: - Prediction Badge (for display on posted banters)

struct PredictionBadge: View {
    let prediction: String
    let homeTeamLogo: String?
    let awayTeamLogo: String?
    
    private var scores: (home: String, away: String) {
        let parts = prediction.split(separator: "-")
        if parts.count == 2 {
            return (String(parts[0]), String(parts[1]))
        }
        return ("0", "0")
    }
    
    var body: some View {
        HStack(spacing: 6) {
            // Home logo
            if let logo = homeTeamLogo {
                TeamLogo(logoURL: logo, size: 18)
            }
            
            // Score
            Text("\(scores.home) - \(scores.away)")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            // Away logo
            if let logo = awayTeamLogo {
                TeamLogo(logoURL: logo, size: 18)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.7))
        )
    }
}

#Preview {
    ZStack {
        Color.gray
        
        VStack(spacing: 20) {
            // Preview with state
            PreviewWrapper()
            
            // Badge preview
            PredictionBadge(
                prediction: "2-1",
                homeTeamLogo: "https://media.api-sports.io/football/teams/42.png",
                awayTeamLogo: "https://media.api-sports.io/football/teams/47.png"
            )
        }
    }
}

// Preview helper to manage state
private struct PreviewWrapper: View {
    @State private var home = 0
    @State private var away = 0
    
    var body: some View {
        InlineScorePrediction(
            match: Match(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: ISO8601DateFormatter().string(from: Date()),
                timestamp: Int(Date().timeIntervalSince1970),
                fixture: Fixture(
                    id: 1,
                    referee: nil,
                    timezone: "UTC",
                    date: ISO8601DateFormatter().string(from: Date()),
                    timestamp: Int(Date().timeIntervalSince1970),
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(
                    id: 39,
                    name: "Premier League",
                    country: "England",
                    logo: "",
                    flag: "",
                    season: 2024,
                    round: "Regular Season - 1"
                ),
                teams: Teams(
                    home: TeamInfo(id: 42, name: "Arsenal", logo: "https://media.api-sports.io/football/teams/42.png", winner: nil),
                    away: TeamInfo(id: 47, name: "Tottenham", logo: "https://media.api-sports.io/football/teams/47.png", winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            homeScore: $home,
            awayScore: $away
        )
    }
}


