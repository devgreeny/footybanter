//
//  LeagueColors.swift
//  Banter
//
//  Competition-specific colors for visual distinction
//

import SwiftUI

// MARK: - Match League Colors
// Note: Color hex extension is defined in CalendarDaySquare.swift

extension Match {
    /// Get the accent color for this match's competition
    var competitionColor: Color {
        switch league.id {
        // European Competitions
        case 2:
            // UEFA Champions League - Blue
            return .blue
            
        // English Competitions
        case 39:
            // Premier League - Purple
            return Color(hex: "38003c")
        case 40:
            // Championship - Navy Blue
            return Color(hex: "003e7e")
        case 45:
            // FA Cup - Gold
            return Color(hex: "ffd700")
        case 48:
            // League Cup / Carabao Cup - Teal
            return .teal
            
        // Spanish - La Liga
        case 140:
            // La Liga - Orange
            return Color(hex: "ff4a00")
            
        // Italian - Serie A
        case 135:
            // Serie A - Blue/Green
            return Color(hex: "008fd7")
            
        // German - Bundesliga
        case 78:
            // Bundesliga - Red
            return Color(hex: "d20515")
            
        // French - Ligue 1
        case 61:
            // Ligue 1 - Green/Blue
            return Color(hex: "dae025")
            
        default:
            // Unknown competition - Gray
            return .gray
        }
    }
    
    /// Get the competition badge text
    var competitionBadge: String {
        switch league.id {
        // European
        case 2:
            return "UCL"
            
        // English
        case 39:
            return "PL"
        case 40:
            return "CH"
        case 45:
            return "FAC"
        case 48:
            return "LC"
            
        // Top 5 Leagues
        case 140:
            return "LL" // La Liga
        case 135:
            return "SA" // Serie A
        case 78:
            return "BL" // Bundesliga
        case 61:
            return "L1" // Ligue 1
            
        default:
            return "?"
        }
    }
    
    /// Get a description of the competition
    var competitionDescription: String {
        league.name
    }
    
    /// Get the league logo URL from MultiLeagueTeams
    var leagueLogo: String? {
        // Try to find the league in our MultiLeagueTeams data
        return MultiLeagueTeams.leagues.first(where: { $0.leagueId == league.id })?.leagueLogo
    }
}


