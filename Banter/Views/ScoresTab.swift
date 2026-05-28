//
//  ScoresTab.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI
import Combine

struct ScoresTab: View {
    @StateObject private var liveMonitor = LiveMatchMonitor.shared
    @State private var selectedMatch: Match?
    @State private var recentResults: [Match] = []
    @State private var isLoadingResults = false
    @State private var selectedDate: Date = Date()
    @State private var dateMatches: [Match] = []
    @State private var isLoadingDateMatches = false
    @State private var showDatePicker = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Monitoring Status
                    monitoringStatusSection
                    
                    // Live Matches
                    if !liveMonitor.liveMatches.isEmpty {
                        liveMatchesSection
                    }
                    
                    // Date Picker Section
                    datePickerSection
                    
                    // Matches by Date
                    if isLoadingDateMatches {
                        dateMatchesLoadingView
                    } else if !dateMatches.isEmpty {
                        dateMatchesSection
                    } else if showDatePicker {
                        emptyDateMatchesView
                    }
                    
                    // Recent Results
                    if !recentResults.isEmpty {
                        recentResultsSection
                    }
                    
                    // Empty state only if nothing to show
                    if liveMonitor.liveMatches.isEmpty && recentResults.isEmpty && !showDatePicker {
                        emptyLiveMatchesView
                    }
                }
                .padding()
            }
            .navigationTitle("⚽ Live Scores")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await liveMonitor.refresh()
                await loadRecentResults()
            }
            .onAppear {
                // Load results once when view appears
                Task {
                    await loadRecentResults()
                }
            }
            .onChange(of: selectedDate) { _, newDate in
                Task {
                    await loadMatchesByDate(newDate)
                }
            }
            .sheet(item: $selectedMatch) { match in
                MatchDetailView(initialMatch: match)
            }
        }
    }
    
    // MARK: - Monitoring Status
    
    private var monitoringStatusSection: some View {
        VStack(spacing: 12) {
            HStack {
                Circle()
                    .fill(liveMonitor.isMonitoring ? Color.green : Color.gray)
                    .frame(width: 12, height: 12)
                
                Text(liveMonitor.isMonitoring ? "Monitoring Active" : "Monitoring Inactive")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Spacer()
                
                if let lastUpdate = liveMonitor.lastUpdateTime {
                    Text("Updated \(timeAgo(lastUpdate))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
            
            if !liveMonitor.isMonitoring {
                Text("Live match monitoring will start automatically when app is active")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }
    
    // MARK: - Live Matches Section
    
    private var liveMatchesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("🔴 Live Now")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(liveMonitor.liveMatches.count) match\(liveMonitor.liveMatches.count == 1 ? "" : "es")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            ForEach(liveMonitor.liveMatches) { match in
                Button {
                    selectedMatch = match
                } label: {
                    LiveMatchCardReal(match: match)
                        .id("\(match.id)-\(liveMonitor.refreshCounter)") // Force refresh on API poll
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    private var emptyLiveMatchesView: some View {
        VStack(spacing: 16) {
            Image(systemName: "sportscourt")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            
            Text("No Live Matches")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("Check back during match day")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Text("Premier League matches typically on:")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            
            VStack(alignment: .leading, spacing: 4) {
                Text("• Saturday: 12:30 PM, 3:00 PM, 5:30 PM")
                Text("• Sunday: 2:00 PM, 4:30 PM")
                Text("• Weekdays: 7:30 PM, 8:00 PM")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 40)
    }
    
    // MARK: - Date Picker Section
    
    private var datePickerSection: some View {
        VStack(spacing: 12) {
            Button {
                withAnimation {
                    showDatePicker.toggle()
                    if showDatePicker && dateMatches.isEmpty {
                        Task {
                            await loadMatchesByDate(selectedDate)
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "calendar")
                        .foregroundColor(.blue)
                    
                    Text("Matches by Date")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    Image(systemName: showDatePicker ? "chevron.up" : "chevron.down")
                        .foregroundColor(.secondary)
                        .font(.caption)
                }
                .padding()
                .background(Color(.systemGray6))
                .cornerRadius(12)
            }
            
            if showDatePicker {
                VStack(spacing: 16) {
                    DatePicker(
                        "Select Date",
                        selection: $selectedDate,
                        in: Date(timeIntervalSince1970: 0)...Date(),
                        displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .padding()
                    .background(Color(.systemBackground))
                    .cornerRadius(12)
                    
                    // Quick Date Buttons
                    HStack(spacing: 12) {
                        QuickDateButton(title: "Today") {
                            selectedDate = Date()
                        }
                        
                        QuickDateButton(title: "Yesterday") {
                            selectedDate = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
                        }
                        
                        QuickDateButton(title: "Last Weekend") {
                            selectedDate = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
                        }
                    }
                }
                .transition(.opacity)
            }
        }
    }
    
    // MARK: - Date Matches Section
    
    private var dateMatchesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("📅 \(formattedSelectedDate)")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(dateMatches.count) match\(dateMatches.count == 1 ? "" : "es")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            ForEach(dateMatches) { match in
                Button {
                    selectedMatch = match
                } label: {
                    if match.fixture.status.isFinished {
                        FinishedMatchCard(match: match)
                    } else if match.fixture.status.isLive {
                        LiveMatchCardReal(match: match)
                    } else {
                        ScheduledMatchCard(match: match)
                    }
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    private var dateMatchesLoadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading matches...")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private var emptyDateMatchesView: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            
            Text("No matches on \(formattedSelectedDate)")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Recent Results Section
    
    private var recentResultsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("📋 Recent Results")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Spacer()
                
                Text("\(recentResults.count) match\(recentResults.count == 1 ? "" : "es")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            ForEach(recentResults) { match in
                Button {
                    selectedMatch = match
                } label: {
                    FinishedMatchCard(match: match)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadRecentResults() async {
        isLoadingResults = true
        do {
            // Load today's finished matches from Firebase
            let today = Date()
            let allMatches = try await FirebaseMatchService.shared.fetchMatchesByDate(today)
            recentResults = allMatches.filter { $0.fixture.status.isFinished }
            print("✅ Loaded \(recentResults.count) finished matches from Firebase")
        } catch {
            print("❌ Error loading recent results: \(error)")
        }
        isLoadingResults = false
    }
    
    private func loadMatchesByDate(_ date: Date) async {
        isLoadingDateMatches = true
        do {
            // Load matches from Firebase instead of direct API call
            dateMatches = try await FirebaseMatchService.shared.fetchMatchesByDate(date)
            print("✅ Loaded \(dateMatches.count) matches from Firebase for selected date")
        } catch {
            print("❌ Error loading matches by date: \(error)")
            dateMatches = []
        }
        isLoadingDateMatches = false
    }
    
    private var formattedSelectedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: selectedDate)
    }
    
    private func timeAgo(_ date: Date) -> String {
        let seconds = Date().timeIntervalSince(date)
        
        if seconds < 60 {
            return "just now"
        } else if seconds < 120 {
            return "1m ago"
        } else if seconds < 3600 {
            return "\(Int(seconds / 60))m ago"
        } else {
            return "\(Int(seconds / 3600))h ago"
        }
    }
}

// MARK: - Live Match Card (Real Matches)

struct LiveMatchCardReal: View {
    let match: Match
    
    var body: some View {
        VStack(spacing: 0) {
            // Status Bar
            HStack {
                if match.fixture.status.short == "ET" {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                        Text("ET \(match.displayMinute)")
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundColor(.orange)
                } else if match.fixture.status.short == "HT" {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                        Text("HALF TIME")
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundColor(.orange)
                } else {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 6, height: 6)
                        Text(match.displayMinute)
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundColor(.red)
                }
                
                Spacer()
                
                Text("Premier League")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            
            // Teams and Score
            VStack(spacing: 16) {
                // Home Team
                HStack {
                    Text(match.teams.home.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("\(match.goals.home ?? 0)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor((match.goals.home ?? 0) > (match.goals.away ?? 0) ? .green : .primary)
                }
                
                Divider()
                
                // Away Team
                HStack {
                    Text(match.teams.away.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("\(match.goals.away ?? 0)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor((match.goals.away ?? 0) > (match.goals.home ?? 0) ? .green : .primary)
                }
            }
            .padding()
            
            // Rival Indicator
            if isRivalLosing(match) {
                Divider()
                HStack {
                    Image(systemName: "flame.fill")
                        .foregroundColor(.orange)
                    Text("BANTER TIME!")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.orange)
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(Color.orange.opacity(0.1))
            }
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
    
    private func isRivalLosing(_ match: Match) -> Bool {
        guard let userTeam = UserPreferences.shared.selectedTeam else { return false }
        let customRivals = UserPreferences.shared.customRivals
        
        let rivalManager = RivalManager.shared
        return rivalManager.isRivalLosing(
            match: match,
            userTeam: userTeam.name,
            customRivals: customRivals
        ) != nil
    }
}

// MARK: - Scheduled Match Card

struct ScheduledMatchCard: View {
    let match: Match
    
    var body: some View {
        VStack(spacing: 0) {
            // Status Bar
            HStack {
                Text(matchTime)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("Scheduled")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            
            // Teams
            VStack(spacing: 16) {
                // Home Team
                HStack {
                    Text(match.teams.home.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("-")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                }
                
                Divider()
                
                // Away Team
                HStack {
                    Text(match.teams.away.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("-")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
    
    private var matchTime: String {
        let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: matchDate)
    }
}

// MARK: - Quick Date Button

struct QuickDateButton: View {
    let title: String
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.blue)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.blue.opacity(0.1))
                .cornerRadius(8)
        }
    }
}

// MARK: - Finished Match Card

struct FinishedMatchCard: View {
    let match: Match
    
    var body: some View {
        VStack(spacing: 0) {
            // Status Bar
            HStack {
                let endStatus = match.fixture.status.short == "AET" ? "FT (AET)" :
                               match.fixture.status.short == "PEN" ? "FT (Pens)" : "FT"
                Text(endStatus)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text("Tap for stats")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(.systemGray6))
            
            // Teams and Score
            VStack(spacing: 16) {
                // Home Team
                HStack {
                    Text(match.teams.home.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("\(match.goals.home ?? 0)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor((match.goals.home ?? 0) > (match.goals.away ?? 0) ? .green : .primary)
                }
                
                Divider()
                
                // Away Team
                HStack {
                    Text(match.teams.away.name)
                        .font(.body)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    Text("\(match.goals.away ?? 0)")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor((match.goals.away ?? 0) > (match.goals.home ?? 0) ? .green : .primary)
                }
            }
            .padding()
        }
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 4, x: 0, y: 2)
    }
}

#Preview {
    ScoresTab()
}
