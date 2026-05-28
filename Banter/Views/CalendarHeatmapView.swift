//
//  CalendarHeatmapView.swift
//  Banter
//
//  Created by Noah Guarini on 11/3/25.
//

import SwiftUI

struct CalendarHeatmapView: View {
    @ObservedObject var viewModel: FixturesViewModel
    @State private var selectedDate: Date?
    @State private var showDayMatches = false
    @State private var currentMonth: Date = Date()
    @State private var userProfile: EnhancedUserProfile?
    @Binding var selectedMatch: Match?
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Month navigation
                monthNavigationView
                
                // Calendar Grid
                monthCalendarView
                
                // Legend
                legendView
            }
            .padding(.vertical)
        }
        .sheet(isPresented: $showDayMatches) {
            if let date = selectedDate, let matches = viewModel.matchesByDate[date] {
                DayMatchesSheet(
                    date: date,
                    matches: matches,
                    isRivalMatch: viewModel.isRivalMatch,
                    getRivalTeams: viewModel.getRivalTeamsInMatch,
                    getLikedTeams: getLikedTeamsInMatch,
                    userTeamName: userProfile?.mainTeam.name ?? viewModel.selectedTeam.name,
                    selectedMatch: $selectedMatch
                )
            }
        }
        .task {
            await loadUserProfile()
        }
    }
    
    // MARK: - Month Navigation
    
    private var monthNavigationView: some View {
        HStack {
            Button {
                currentMonth = Calendar.current.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3)
                    .foregroundColor(.primary)
            }
            
            Spacer()
            
            Text(monthYearString(currentMonth))
                .font(.headline)
                .fontWeight(.bold)
            
            Spacer()
            
            Button {
                currentMonth = Calendar.current.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
            } label: {
                Image(systemName: "chevron.right")
                    .font(.title3)
                    .foregroundColor(.primary)
            }
        }
        .padding(.horizontal)
    }
    
    // MARK: - Month Calendar View
    
    private var monthCalendarView: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Day labels
            dayLabelsView(squareSize: monthSquareSize)
            
            // Calendar grid for current month
            let weeks = getWeeksInMonth(currentMonth)
            ForEach(0..<weeks.count, id: \.self) { weekIndex in
                HStack(spacing: 4) {
                    ForEach(0..<7) { dayIndex in
                        let day = weeks[weekIndex][dayIndex]
                        if let date = day {
                            daySquareButton(date: date, squareSize: monthSquareSize)
                        } else {
                            // Empty space for days not in this month
                            Rectangle()
                                .fill(Color.clear)
                                .frame(width: monthSquareSize, height: monthSquareSize)
                        }
                    }
                }
            }
        }
        .padding(.horizontal)
    }
    
    // MARK: - Day Labels
    
    private func dayLabelsView(squareSize: CGFloat) -> some View {
        HStack(spacing: 4) {
            ForEach(["S", "M", "T", "W", "T", "F", "S"], id: \.self) { day in
                Text(day)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                    .frame(width: squareSize, height: 20)
            }
        }
    }
    
    // MARK: - Day Square Button
    
    private func daySquareButton(date: Date, squareSize: CGFloat) -> some View {
        Button {
            if let matches = viewModel.matchesByDate[Calendar.current.startOfDay(for: date)], !matches.isEmpty {
                selectedDate = date
                showDayMatches = true
            }
        } label: {
            CalendarDaySquare(
                date: date,
                matches: viewModel.matchesByDate[Calendar.current.startOfDay(for: date)] ?? [],
                userTeamId: viewModel.selectedTeam.id,
                rivalTeamNames: rivalManager.getRivals(for: viewModel.selectedTeam.name),
                squareSize: squareSize
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Legend
    
    private var legendView: some View {
        VStack(spacing: 12) {
            Text("Legend")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            
            VStack(spacing: 8) {
                HStack(spacing: 16) {
                    legendItem(color: Color(hex: "38003c"), label: "Your Home")
                    legendItem(color: Color(hex: "ffffff"), label: "Your Away", hasBorder: true)
                    legendItem(color: Color(hex: "04f5ff"), label: "Rivals")
                }
                
                HStack(spacing: 16) {
                    legendItem(color: .purple, label: "PL")
                    legendItem(color: .blue, label: "UCL")
                    legendItem(color: Color(red: 1.0, green: 0.84, blue: 0.0), label: "FA Cup")
                    legendItem(color: .teal, label: "League Cup")
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
        .padding(.horizontal)
    }
    
    private func legendItem(color: Color, label: String, hasBorder: Bool = false) -> some View {
        HStack(spacing: 6) {
            Rectangle()
                .fill(color)
                .frame(width: 12, height: 12)
                .cornerRadius(2)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(hasBorder ? Color(.systemGray4) : Color.clear, lineWidth: 1)
                )
            
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
    
    // MARK: - Helper Methods
    
    private var monthSquareSize: CGFloat {
        let screenWidth = UIScreen.main.bounds.width
        let availableWidth = screenWidth - 32 - (6 * 4) // padding + gaps
        return floor(availableWidth / 7)
    }
    
    private func getWeeksInMonth(_ month: Date) -> [[Date?]] {
        let calendar = Calendar.current
        
        guard let monthInterval = calendar.dateInterval(of: .month, for: month) else {
            return []
        }
        
        var weeks: [[Date?]] = []
        var currentWeek: [Date?] = []
        
        // Get first day of month and determine starting weekday
        let firstDay = monthInterval.start
        let firstWeekday = calendar.component(.weekday, from: firstDay) // 1 = Sunday
        
        // Fill in empty days at start of first week
        for _ in 1..<firstWeekday {
            currentWeek.append(nil)
        }
        
        // Get all days in the month
        let range = calendar.range(of: .day, in: .month, for: month)!
        
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: firstDay) {
                currentWeek.append(date)
                
                // If week is complete, add to weeks array
                if currentWeek.count == 7 {
                    weeks.append(currentWeek)
                    currentWeek = []
                }
            }
        }
        
        // Fill remaining days in last week with nil
        if !currentWeek.isEmpty {
            while currentWeek.count < 7 {
                currentWeek.append(nil)
            }
            weeks.append(currentWeek)
        }
        
        return weeks
    }
    
    private func monthYearString(_ month: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: month)
    }
    
    private func loadUserProfile() async {
        do {
            guard let userId = EnhancedFirebaseManager.shared.currentUserId else { return }
            if let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                await MainActor.run {
                    self.userProfile = profile
                    print("✅ CalendarHeatmapView: Profile loaded")
                }
            }
        } catch {
            print("❌ CalendarHeatmapView: Failed to load profile: \(error)")
        }
    }
    
    private func getLikedTeamsInMatch(_ match: Match) -> Set<String> {
        var likedTeamNames: [String] = []
        if let profile = userProfile {
            likedTeamNames = profile.likedTeams.map { $0.name }
        }
        
        var teamsInMatch = Set<String>()
        if likedTeamNames.contains(match.teams.home.name) {
            teamsInMatch.insert(match.teams.home.name)
        }
        if likedTeamNames.contains(match.teams.away.name) {
            teamsInMatch.insert(match.teams.away.name)
        }
        return teamsInMatch
    }
    
    private let rivalManager = RivalManager.shared
}

#Preview {
    CalendarHeatmapView(
        viewModel: FixturesViewModel(),
        selectedMatch: .constant(nil)
    )
}

