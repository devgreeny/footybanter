//
//  CalendarDaySquare.swift
//  Banter
//
//  Created by Noah Guarini on 11/3/25.
//

import SwiftUI

struct CalendarDaySquare: View {
    let date: Date
    let matches: [Match]
    let userTeamId: Int
    let rivalTeamNames: [String]
    let squareSize: CGFloat
    
    var body: some View {
        ZStack {
            if matches.isEmpty {
                // Empty day - gray
                Rectangle()
                    .fill(Color(.systemGray5))
            } else if matchColors.count == 1 {
                // Single match type
                Rectangle()
                    .fill(matchColors[0])
            } else {
                // Multiple match types - split with gradient
                LinearGradient(
                    colors: matchColors,
                    startPoint: .leading,
                    endPoint: .trailing
                )
            }
        }
        .frame(width: squareSize, height: squareSize)
        .cornerRadius(3)
        .overlay(
            // Add border for white (away) squares so they're visible
            RoundedRectangle(cornerRadius: 3)
                .stroke(needsBorder ? Color(.systemGray4) : Color.clear, lineWidth: 1)
        )
    }
    
    private var matchColors: [Color] {
        var colors: [Color] = []
        var hasHome = false
        var hasAway = false
        var hasHatewatch = false
        var competitionColors: Set<Color> = []
        
        for match in matches {
            let isHomeMatch = match.teams.home.id == userTeamId
            let isAwayMatch = match.teams.away.id == userTeamId
            let isRivalMatch = rivalTeamNames.contains(match.teams.home.name) || 
                             rivalTeamNames.contains(match.teams.away.name)
            
            if isHomeMatch && !hasHome {
                colors.append(Color(hex: "38003c"))  // Premier League purple for home
                hasHome = true
            } else if isAwayMatch && !hasAway {
                colors.append(Color(hex: "ffffff"))  // White for away
                hasAway = true
            } else if isRivalMatch && !hasHatewatch {
                colors.append(Color(hex: "04f5ff"))  // Cyan for hatewatch
                hasHatewatch = true
            } else {
                // Use competition color for other matches
                competitionColors.insert(match.competitionColor)
            }
        }
        
        // Add competition colors for neutral matches
        colors.append(contentsOf: Array(competitionColors))
        
        return colors
    }
    
    private var needsBorder: Bool {
        // Add border if any color is white
        matchColors.contains { color in
            color == Color(hex: "ffffff")
        }
    }
}

// MARK: - Color Extension for Hex

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

#Preview {
    VStack(spacing: 20) {
        // Home match
        CalendarDaySquare(
            date: Date(),
            matches: [],
            userTeamId: 61,
            rivalTeamNames: [],
            squareSize: 30
        )
        
        // Away match
        CalendarDaySquare(
            date: Date(),
            matches: [],
            userTeamId: 61,
            rivalTeamNames: [],
            squareSize: 30
        )
        
        // Hatewatch
        CalendarDaySquare(
            date: Date(),
            matches: [],
            userTeamId: 61,
            rivalTeamNames: ["Arsenal", "Tottenham"],
            squareSize: 30
        )
    }
    .padding()
}

