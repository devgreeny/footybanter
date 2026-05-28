//
//  Gameweek.swift
//  Banter
//
//  Represents a Premier League gameweek
//

import Foundation

struct Gameweek: Identifiable, Hashable {
    let id: Int // Gameweek number
    let number: Int
    let startDate: Date
    let endDate: Date
    var matches: [Match]
    
    init(number: Int, startDate: Date, endDate: Date, matches: [Match] = []) {
        self.id = number
        self.number = number
        self.startDate = startDate
        self.endDate = endDate
        self.matches = matches
    }
    
    /// Formatted date range for display
    var dateRangeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        
        let calendar = Calendar.current
        if calendar.isDate(startDate, equalTo: endDate, toGranularity: .month) {
            // Same month: "Nov 4-10"
            let startDay = calendar.component(.day, from: startDate)
            let monthString = formatter.monthSymbols[calendar.component(.month, from: startDate) - 1]
            return "\(monthString) \(startDay)-\(calendar.component(.day, from: endDate))"
        } else {
            // Different months: "Oct 28 - Nov 3"
            return "\(formatter.string(from: startDate)) - \(formatter.string(from: endDate))"
        }
    }
    
    /// Check if gameweek is in progress
    var isInProgress: Bool {
        let now = Date()
        return now >= startDate && now <= endDate
    }
    
    /// Check if gameweek is in the past
    var isPast: Bool {
        return Date() > endDate
    }
    
    /// Check if gameweek is in the future
    var isFuture: Bool {
        return Date() < startDate
    }
    
    /// Count of matches with moments from friends
    var matchesWithMomentsCount: Int {
        // Will be populated by BanterMomentStore
        return 0 // Placeholder for now
    }
}



