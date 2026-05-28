//
//  TeamNameMapper.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation

/// Maps between API full names and user-friendly short names
/// Supports API-Football (API-Sports) naming conventions
struct TeamNameMapper {
    
    // MARK: - Legacy API Name → Short Name Mapping
    
    /// Legacy mapping for full names with suffixes (FC, AFC, etc.)
    /// We display user-friendly short names
    static let apiToShort: [String: String] = [
        "AFC Bournemouth": "Bournemouth",
        "Arsenal FC": "Arsenal",
        "Aston Villa FC": "Villa",
        "Brentford FC": "Brentford",
        "Brighton & Hove Albion FC": "Brighton",
        "Burnley FC": "Burnley",
        "Chelsea FC": "Chelsea",
        "Crystal Palace FC": "Palace",
        "Everton FC": "Everton",
        "Fulham FC": "Fulham",
        "Leeds United FC": "Leeds",
        "Liverpool FC": "Liverpool",
        "Manchester City FC": "Man City",
        "Manchester United FC": "Man United",
        "Newcastle United FC": "Newcastle",
        "Nottingham Forest FC": "Forest",
        "Sunderland AFC": "Sunderland",
        "Tottenham Hotspur FC": "Spurs",
        "West Ham United FC": "West Ham",
        "Wolverhampton Wanderers FC": "Wolves",
    ]
    
    // MARK: - API-Football Name Mapping (1:1 - we use their names directly)
    
    /// API-Football returns clean team names - we use them as-is
    /// Based on actual 2025 Premier League teams from API-Football
    static let apiFootballToShort: [String: String] = [
        "Arsenal": "Arsenal",
        "Aston Villa": "Aston Villa",
        "Bournemouth": "Bournemouth",
        "Brentford": "Brentford",
        "Brighton": "Brighton",
        "Burnley": "Burnley",
        "Chelsea": "Chelsea",
        "Crystal Palace": "Crystal Palace",
        "Everton": "Everton",
        "Fulham": "Fulham",
        "Leeds": "Leeds",
        "Liverpool": "Liverpool",
        "Manchester City": "Manchester City",
        "Manchester United": "Manchester United",
        "Newcastle": "Newcastle",
        "Nottingham Forest": "Nottingham Forest",
        "Sunderland": "Sunderland",
        "Tottenham": "Tottenham",
        "West Ham": "West Ham",
        "Wolves": "Wolves",
    ]
    
    // MARK: - Short Name → API Name Mapping (for queries)
    
    static let shortToApi: [String: String] = [
        "Bournemouth": "AFC Bournemouth",
        "Arsenal": "Arsenal FC",
        "Villa": "Aston Villa FC",
        "Brentford": "Brentford FC",
        "Brighton": "Brighton & Hove Albion FC",
        "Burnley": "Burnley FC",
        "Chelsea": "Chelsea FC",
        "Palace": "Crystal Palace FC",
        "Everton": "Everton FC",
        "Fulham": "Fulham FC",
        "Leeds": "Leeds United FC",
        "Liverpool": "Liverpool FC",
        "Man City": "Manchester City FC",
        "Man United": "Manchester United FC",
        "Newcastle": "Newcastle United FC",
        "Forest": "Nottingham Forest FC",
        "Sunderland": "Sunderland AFC",
        "Spurs": "Tottenham Hotspur FC",
        "West Ham": "West Ham United FC",
        "Wolves": "Wolverhampton Wanderers FC",
    ]
    
    // MARK: - Helper Methods
    
    /// Convert API name to short name
    /// Checks both legacy and API-Football mappings
    /// Falls back to original name if no mapping exists
    static func toShortName(_ apiName: String) -> String {
        return apiToShort[apiName] ?? apiFootballToShort[apiName] ?? apiName
    }
    
    /// Convert short name to API name
    /// Falls back to original name if no mapping exists
    static func toApiName(_ shortName: String) -> String {
        return shortToApi[shortName] ?? shortName
    }
    
    /// All current Premier League teams (API-Football names, alphabetically sorted)
    static let allShortNames: [String] = [
        "Arsenal",
        "Aston Villa",
        "Bournemouth",
        "Brentford",
        "Brighton",
        "Burnley",
        "Chelsea",
        "Crystal Palace",
        "Everton",
        "Fulham",
        "Leeds",
        "Liverpool",
        "Manchester City",
        "Manchester United",
        "Newcastle",
        "Nottingham Forest",
        "Sunderland",
        "Tottenham",
        "West Ham",
        "Wolves"
    ]
}

