//
//  GameHeaderCard.swift
//  Banter
//
//  Game header card for the banter feed
//

import SwiftUI

struct GameHeaderCard: View {
    let match: FeedMatchInfo
    
    var body: some View {
        VStack(spacing: 8) {
            // League badge and status
            HStack {
                leagueBadge
                
                Spacer()
                
                statusBadge
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            
            // Teams and score
            HStack(spacing: 16) {
                // Home team
                Text(match.homeTeam)
                    .font(.headline)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                
                // Score
                Text(match.scoreString)
                    .font(.system(size: 32, weight: .heavy))
                    .foregroundColor(.primary)
                    .frame(width: 70)
                
                // Away team
                Text(match.awayTeam)
                    .font(.headline)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            
            // Timestamp
            Text(timeAgoString(from: match.timestamp))
                .font(.caption2)
                .foregroundColor(.secondary)
                .padding(.bottom, 10)
        }
        .frame(height: 110)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    leagueColor.opacity(0.15),
                    leagueColor.opacity(0.05)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(leagueColor.opacity(0.3), lineWidth: 2)
        )
    }
    
    // MARK: - Components
    
    private var leagueBadge: some View {
        Text(leagueAbbreviation)
            .font(.caption)
            .fontWeight(.bold)
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(leagueColor)
            .cornerRadius(8)
    }
    
    private var statusBadge: some View {
        Text(match.displayStatus)
            .font(.caption)
            .fontWeight(.bold)
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(statusColor)
            .cornerRadius(8)
    }
    
    // MARK: - Computed Properties
    
    private var leagueAbbreviation: String {
        switch match.leagueId {
        case 39:
            return "PL"
        case 2:
            return "UCL"
        case 45:
            return "FA Cup"
        case 48:
            return "LC"
        default:
            return "⚽"
        }
    }
    
    private var leagueColor: Color {
        switch match.leagueId {
        case 39: // Premier League
            return .purple
        case 2: // Champions League
            return .blue
        case 45: // FA Cup
            return Color(red: 1.0, green: 0.84, blue: 0.0)
        case 48: // League Cup
            return .teal
        default:
            return .gray
        }
    }
    
    private var statusColor: Color {
        switch match.displayStatus.uppercased() {
        case "LIVE", "1H", "2H":
            return .red
        case "HT":
            return .orange
        case "FT":
            return .gray
        default:
            return .secondary.opacity(0.8)
        }
    }
    
    private func timeAgoString(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        
        if interval < 60 {
            return "Just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)m ago"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h ago"
        } else if interval < 604800 { // Less than a week
            let days = Int(interval / 86400)
            return "\(days)d ago"
        } else {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            return formatter.string(from: date)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        GameHeaderCard(match: FeedMatchInfo(
            matchId: 1,
            homeTeam: "Arsenal",
            awayTeam: "Chelsea",
            homeScore: 2,
            awayScore: 1,
            status: "FT",
            leagueName: "Premier League",
            leagueId: 39,
            timestamp: Date().addingTimeInterval(-3600)
        ))
        
        GameHeaderCard(match: FeedMatchInfo(
            matchId: 2,
            homeTeam: "Man Utd",
            awayTeam: "Liverpool",
            homeScore: 0,
            awayScore: 3,
            status: "LIVE",
            leagueName: "UEFA Champions League",
            leagueId: 2,
            timestamp: Date()
        ))
    }
    .padding()
}

