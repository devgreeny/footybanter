//
//  MomentHeader.swift
//  Banter
//
//  Header showing match + moment info with team logos
//

import SwiftUI

struct MomentHeader: View {
    let homeTeam: String
    let awayTeam: String
    let score: String
    let minute: Int
    let momentType: String
    let banterCount: Int
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Match matchup with logos
            HStack(spacing: 12) {
                // Home team
                TeamLogoAndName(teamName: homeTeam, size: 32)
                
                Text("vs")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fontWeight(.semibold)
                
                // Away team
                TeamLogoAndName(teamName: awayTeam, size: 32)
            }
            
            // Score
            Text(score)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            // Moment info
            HStack(spacing: 8) {
                Image(systemName: iconForMoment(momentType))
                    .font(.subheadline)
                    .foregroundColor(colorForMoment(momentType))
                
                Text(momentType)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(colorForMoment(momentType))
                
                Text("•")
                    .foregroundColor(.secondary)
                
                Text("\(minute)'")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("•")
                    .foregroundColor(.secondary)
                
                Text("\(banterCount) \(banterCount == 1 ? "banter" : "banters")")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    private func iconForMoment(_ moment: String) -> String {
        switch moment.lowercased() {
        case "pre-match": return "flag.checkered"
        case "goal": return "soccerball"
        case "red card": return "rectangle.fill"
        case "yellow card": return "rectangle.fill"
        case "post-match": return "flag.fill"
        default: return "clock"
        }
    }
    
    private func colorForMoment(_ moment: String) -> Color {
        switch moment.lowercased() {
        case "pre-match": return .blue
        case "goal": return .green
        case "red card": return .red
        case "yellow card": return .yellow
        case "post-match": return .purple
        default: return .secondary
        }
    }
}

struct TeamLogoAndName: View {
    let teamName: String
    let size: CGFloat
    
    var body: some View {
        HStack(spacing: 8) {
            // Team logo placeholder (you can replace with actual logos)
            Circle()
                .fill(teamColor(for: teamName))
                .frame(width: size, height: size)
                .overlay(
                    Text(teamInitials(for: teamName))
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundColor(.white)
                )
            
            Text(teamName)
                .font(.headline)
                .fontWeight(.bold)
        }
    }
    
    private func teamInitials(for team: String) -> String {
        let words = team.split(separator: " ")
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(team.prefix(3)).uppercased()
    }
    
    private func teamColor(for team: String) -> Color {
        // You can customize colors per team
        switch team.lowercased() {
        case "arsenal": return Color.red
        case "chelsea": return Color.blue
        case "liverpool": return Color.red.opacity(0.8)
        case "man city", "manchester city": return Color.cyan
        case "tottenham": return Color.white.opacity(0.9)
        default: return Color.gray
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        MomentHeader(
            homeTeam: "Arsenal",
            awayTeam: "Tottenham",
            score: "2-1",
            minute: 45,
            momentType: "Goal",
            banterCount: 3
        )
        
        MomentHeader(
            homeTeam: "Chelsea",
            awayTeam: "Man City",
            score: "0-0",
            minute: 0,
            momentType: "Pre-Match",
            banterCount: 5
        )
    }
    .padding()
}

