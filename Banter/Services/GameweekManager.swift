//
//  GameweekManager.swift
//  Banter
//
//  Organizes matches by gameweek
//

import Foundation

class GameweekManager {
    static let shared = GameweekManager()
    
    private init() {}
    
    // MARK: - Gameweek Organization
    
    /// Organize matches into gameweeks
    func organizeMatchesIntoGameweeks(_ matches: [Match]) -> [Gameweek] {
        print("📅 Organizing \(matches.count) matches into gameweeks...")
        
        // Group matches by round (gameweek)
        let matchesByRound = Dictionary(grouping: matches) { match in
            match.league.round
        }
        
        // Create gameweeks
        var gameweeks: [Gameweek] = []
        
        for (round, roundMatches) in matchesByRound {
            // Extract gameweek number from round string (e.g., "Regular Season - 12" -> 12)
            let gameweekNumber = extractGameweekNumber(from: round ?? "Regular Season - 0")
            
            // Get date range for this gameweek
            let sortedMatches = roundMatches.sorted { $0.timestamp < $1.timestamp }
            guard let firstMatch = sortedMatches.first,
                  let lastMatch = sortedMatches.last else {
                continue
            }
            
            let startDate = Date(timeIntervalSince1970: TimeInterval(firstMatch.timestamp))
            let endDate = Date(timeIntervalSince1970: TimeInterval(lastMatch.timestamp))
            
            let gameweek = Gameweek(
                number: gameweekNumber,
                startDate: startDate,
                endDate: endDate,
                matches: sortedMatches
            )
            
            gameweeks.append(gameweek)
        }
        
        // Sort by gameweek number
        let sortedGameweeks = gameweeks.sorted { $0.number < $1.number }
        
        print("✅ Created \(sortedGameweeks.count) gameweeks")
        return sortedGameweeks
    }
    
    /// Extract gameweek number from round string
    private func extractGameweekNumber(from round: String) -> Int {
        // Format is typically "Regular Season - 12"
        let components = round.components(separatedBy: " - ")
        if let numberString = components.last,
           let number = Int(numberString) {
            return number
        }
        
        // Fallback: try to extract any number from the string
        let numbers = round.components(separatedBy: CharacterSet.decimalDigits.inverted)
            .filter { !$0.isEmpty }
            .compactMap { Int($0) }
        
        return numbers.first ?? 0
    }
    
    /// Get current gameweek
    func getCurrentGameweek(from gameweeks: [Gameweek]) -> Gameweek? {
        // Find gameweek in progress
        if let current = gameweeks.first(where: { $0.isInProgress }) {
            return current
        }
        
        // If no gameweek in progress, find the most recent completed one
        let pastGameweeks = gameweeks.filter { $0.isPast }
        return pastGameweeks.max { $0.number < $1.number }
    }
    
    /// Get gameweek by number
    func getGameweek(number: Int, from gameweeks: [Gameweek]) -> Gameweek? {
        return gameweeks.first { $0.number == number }
    }
    
    /// Get next gameweek
    func getNextGameweek(from current: Gameweek, in gameweeks: [Gameweek]) -> Gameweek? {
        let nextNumber = current.number + 1
        return gameweeks.first { $0.number == nextNumber }
    }
    
    /// Get previous gameweek
    func getPreviousGameweek(from current: Gameweek, in gameweeks: [Gameweek]) -> Gameweek? {
        let previousNumber = current.number - 1
        return gameweeks.first { $0.number == previousNumber }
    }
    
    /// Get gameweeks in a specific date range
    func getGameweeks(from startDate: Date, to endDate: Date, in gameweeks: [Gameweek]) -> [Gameweek] {
        return gameweeks.filter { gameweek in
            // Gameweek overlaps with date range
            gameweek.startDate <= endDate && gameweek.endDate >= startDate
        }
    }
    
    /// Get season overview (all gameweeks grouped by month)
    func getSeasonOverview(from gameweeks: [Gameweek]) -> [String: [Gameweek]] {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        
        let grouped = Dictionary(grouping: gameweeks) { gameweek in
            formatter.string(from: gameweek.startDate)
        }
        
        return grouped
    }
}



