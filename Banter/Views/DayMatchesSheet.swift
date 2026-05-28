//
//  DayMatchesSheet.swift
//  Banter
//
//  Created by Noah Guarini on 11/3/25.
//

import SwiftUI

struct DayMatchesSheet: View {
    let date: Date
    let matches: [Match]
    let isRivalMatch: (Match) -> Bool
    let getRivalTeams: (Match) -> Set<String>
    let getLikedTeams: (Match) -> Set<String>
    let userTeamName: String?
    @Binding var selectedMatch: Match?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(matches) { match in
                        CalendarFixtureCard(
                            match: match,
                            isRivalMatch: isRivalMatch(match),
                            rivalTeams: getRivalTeams(match),
                            likedTeams: getLikedTeams(match),
                            userTeamName: userTeamName,
                            onTap: {
                                selectedMatch = match
                                dismiss()
                            }
                        )
                    }
                }
                .padding()
            }
            .navigationTitle(formatDate(date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else if calendar.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) {
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: date)
        } else {
            formatter.dateFormat = "EEEE, MMMM d"
            return formatter.string(from: date)
        }
    }
}


