//
//  MatchDetailView.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

enum MatchDetailTab: String, CaseIterable {
    case stats = "Stats"
    case keyMoments = "Key Moments"
}

struct MatchDetailView: View {
    let initialMatch: Match
    @ObservedObject private var liveMonitor = LiveMatchMonitor.shared
    @Environment(\.dismiss) var dismiss
    @State private var statistics: FormattedMatchStatistics?
    @State private var matchEvents: [MatchEventTimeline] = []
    @State private var isLoadingStats = false
    @State private var isLoadingEvents = false
    @State private var errorMessage: String?
    @State private var eventsErrorMessage: String?
    @State private var selectedTab: MatchDetailTab = .stats
    
    // API calls removed - all data now comes from Firebase via Cloud Functions
    
    // Find the live version of this match, fallback to initial if not live
    private var currentMatch: Match {
        liveMonitor.liveMatches.first(where: { $0.id == initialMatch.id }) ?? initialMatch
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Match Header
                    matchHeaderSection
                    
                    // Score Breakdown
                    if shouldShowScoreBreakdown {
                        scoreBreakdownSection
                    }
                    
                    // Tab Picker - always show
                    Picker("View", selection: $selectedTab) {
                        ForEach(MatchDetailTab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    
                    // Content based on selected tab
                    if selectedTab == .stats {
                        // Statistics Section
                        if isLoadingStats {
                            loadingView
                        } else if let error = errorMessage {
                            errorView(error)
                        } else if let stats = statistics {
                            statisticsSection(stats)
                        }
                    } else {
                        // Key Moments Section
                        if isLoadingEvents {
                            loadingEventsView
                        } else if let error = eventsErrorMessage {
                            eventsErrorView(error)
                        } else if matchEvents.isEmpty {
                            noEventsView
                        } else {
                            keyMomentsSection
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Match Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadMatchData()
            }
        }
    }
    
    // MARK: - Match Header
    
    private var matchHeaderSection: some View {
        VStack(spacing: 16) {
            // Status Badge
            HStack {
                if currentMatch.fixture.status.isLive {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)
                        Text(statusText)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundColor(statusColor)
                    }
                } else if currentMatch.fixture.status.isFinished {
                    Text(finishStatusText)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                } else {
                    Text("SCHEDULED")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(currentMatch.league.name)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            // Teams and Score
            HStack(spacing: 20) {
                // Home Team
                VStack(spacing: 8) {
                    Text(currentMatch.teams.home.name)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                    
                    Text("\(currentMatch.goals.home ?? 0)")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor((currentMatch.goals.home ?? 0) > (currentMatch.goals.away ?? 0) ? .green : .primary)
                }
                .frame(maxWidth: .infinity)
                
                Text("-")
                    .font(.title)
                    .foregroundColor(.secondary)
                
                // Away Team
                VStack(spacing: 8) {
                    Text(currentMatch.teams.away.name)
                        .font(.title3)
                        .fontWeight(.semibold)
                        .multilineTextAlignment(.center)
                    
                    Text("\(currentMatch.goals.away ?? 0)")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor((currentMatch.goals.away ?? 0) > (currentMatch.goals.home ?? 0) ? .green : .primary)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.vertical, 8)
            
            // Match Date/Time
            if let timestamp = currentMatch.fixture.timestamp {
                Text(formattedDate(timestamp: timestamp))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    // MARK: - Score Breakdown Section
    
    private var scoreBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Score Timeline")
                .font(.headline)
                .fontWeight(.bold)
            
            VStack(spacing: 8) {
                // Halftime
                if let htHome = currentMatch.score.halftime.home, let htAway = currentMatch.score.halftime.away {
                    ScoreBreakdownRow(
                        period: "Half Time",
                        homeScore: htHome,
                        awayScore: htAway,
                        icon: "clock"
                    )
                }
                
                // Full Time
                if let ftHome = currentMatch.score.fulltime.home, let ftAway = currentMatch.score.fulltime.away {
                    ScoreBreakdownRow(
                        period: "Full Time",
                        homeScore: ftHome,
                        awayScore: ftAway,
                        icon: "flag.checkered"
                    )
                }
                
                // Extra Time (if applicable)
                if let etHome = currentMatch.score.extratime.home, let etAway = currentMatch.score.extratime.away {
                    ScoreBreakdownRow(
                        period: "Extra Time",
                        homeScore: etHome,
                        awayScore: etAway,
                        icon: "plus.circle",
                        isHighlight: true
                    )
                }
                
                // Penalties (if applicable)
                if let penHome = currentMatch.score.penalty.home, let penAway = currentMatch.score.penalty.away {
                    ScoreBreakdownRow(
                        period: "Penalties",
                        homeScore: penHome,
                        awayScore: penAway,
                        icon: "scope",
                        isHighlight: true
                    )
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
    }
    
    // MARK: - Statistics Section
    
    private func statisticsSection(_ stats: FormattedMatchStatistics) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Match Statistics")
                .font(.title2)
                .fontWeight(.bold)
            
            VStack(spacing: 12) {
                ForEach(FormattedMatchStatistics.keyStats, id: \.self) { statKey in
                    StatRow(
                        statName: statKey,
                        homeValue: stats.getStat(statKey, isHome: true),
                        awayValue: stats.getStat(statKey, isHome: false),
                        homeTeam: stats.homeTeam,
                        awayTeam: stats.awayTeam
                    )
                }
            }
        }
    }
    
    // MARK: - Loading & Error States
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Loading statistics...")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40))
                .foregroundColor(.orange)
            
            Text("Statistics Unavailable")
                .font(.headline)
            
            Text(message)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Retry") {
                Task {
                    await loadStatistics()
                }
            }
            .font(.caption)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    // MARK: - Key Moments Section
    
    private var keyMomentsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Key Moments")
                .font(.title2)
                .fontWeight(.bold)
            
            VStack(spacing: 12) {
                ForEach(matchEvents) { event in
                    MatchEventRow(
                        event: event,
                        homeTeamId: currentMatch.teams.home.id,
                        awayTeamId: currentMatch.teams.away.id
                    )
                }
            }
        }
    }
    
    // MARK: - Data Loading
    
    private func loadMatchData() async {
        await loadStatistics()
        await loadEvents()
    }
    
    private func loadStatistics() async {
        isLoadingStats = true
        errorMessage = nil
        
        print("📊 Loading statistics for match ID: \(currentMatch.id) from Firebase")
        
        do {
            // Fetch match statistics from Firestore
            let stats = try await FirebaseManager.shared.fetchMatchStatistics(matchId: currentMatch.id)
            self.statistics = stats
            print("✅ Successfully loaded statistics from Firebase")
        } catch {
            print("❌ Failed to load statistics from Firebase: \(error)")
            errorMessage = "Statistics not available for this match"
        }
        
        isLoadingStats = false
    }
    
    private func loadEvents() async {
        isLoadingEvents = true
        eventsErrorMessage = nil
        
        print("🔍 Loading events for match ID: \(currentMatch.id) from Firebase")
        
        do {
            // Fetch match events from Firestore
            let events = try await FirebaseManager.shared.fetchMatchEvents(matchId: currentMatch.id)
            
            // Convert from MatchEvent to MatchEventTimeline format
            let timelineEvents: [MatchEventTimeline] = events.compactMap { event in
                // Skip events without team info
                guard let teamId = event.teamId, let teamName = event.teamName else {
                    return nil
                }
                
                // Map our MatchEvent to MatchEventTimeline
                return MatchEventTimeline(
                    time: MatchEventTime(elapsed: event.minute, extra: nil),
                    team: MatchEventTeam(
                        id: teamId,
                        name: teamName,
                        logo: ""  // We don't store logos in events
                    ),
                    player: MatchEventPlayer(
                        id: nil,
                        name: event.player
                    ),
                    assist: event.assist != nil ? MatchEventPlayer(id: nil, name: event.assist) : nil,
                    type: event.eventType.rawValue,
                    detail: event.detail ?? event.description,
                    comments: nil
                )
            }
            
            // Deduplicate events (API sometimes sends same event twice with different minutes)
            let dedupedEvents = deduplicateEvents(timelineEvents)
            
            self.matchEvents = dedupedEvents.sorted { ($0.time.elapsed ?? 0) < ($1.time.elapsed ?? 0) }
            print("✅ Successfully loaded \(dedupedEvents.count) match events from Firebase (deduped from \(timelineEvents.count))")
            
            if dedupedEvents.isEmpty {
                print("⚠️ No events found for this match")
                eventsErrorMessage = "No key moments yet"
            }
        } catch {
            print("❌ Failed to load events from Firebase: \(error)")
            eventsErrorMessage = "Unable to load key moments"
        }
        
        isLoadingEvents = false
    }
    
    /// Deduplicate events that appear to be the same (API bug sends duplicates)
    /// Groups events by type+team+player within a 3-minute window and keeps the best one
    private func deduplicateEvents(_ events: [MatchEventTimeline]) -> [MatchEventTimeline] {
        var result: [MatchEventTimeline] = []
        var seen: Set<String> = []
        
        // Sort by minute first, then by whether player name exists (prefer non-null)
        let sortedEvents = events.sorted { event1, event2 in
            let minute1 = event1.time.elapsed ?? 0
            let minute2 = event2.time.elapsed ?? 0
            
            // If same minute range (within 3 min), prefer the one with player info
            if abs(minute1 - minute2) <= 3 {
                let hasPlayer1 = event1.player.name != nil && event1.player.name != "Player"
                let hasPlayer2 = event2.player.name != nil && event2.player.name != "Player"
                if hasPlayer1 != hasPlayer2 {
                    return hasPlayer1 // Put events with player info first
                }
            }
            return minute1 < minute2
        }
        
        for event in sortedEvents {
            // Create a dedup key: type + team + normalized player + minute bucket (3-min window)
            let minuteBucket = ((event.time.elapsed ?? 0) / 3) * 3
            let playerName = event.player.name ?? "unknown"
            let teamId = event.team.id
            let eventType = event.type
            
            // For substitutions, include the assist (player coming on) in the key
            let assistName = event.assist?.name ?? ""
            
            let dedupKey = "\(eventType)_\(teamId)_\(playerName)_\(assistName)_\(minuteBucket)"
            
            if !seen.contains(dedupKey) {
                seen.insert(dedupKey)
                result.append(event)
            }
        }
        
        return result
    }
    
    // MARK: - Helpers
    
    private func formattedDate(timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
    
    private var statusText: String {
        switch currentMatch.fixture.status.short {
        case "ET":
            return "EXTRA TIME • \(currentMatch.displayMinute)"
        case "HT":
            return "HALF TIME"
        case "2H":
            return "LIVE • \(currentMatch.displayMinute)"
        default:
            return "LIVE • \(currentMatch.displayMinute)"
        }
    }
    
    private var statusColor: Color {
        switch currentMatch.fixture.status.short {
        case "ET":
            return .orange
        case "HT":
            return .orange
        default:
            return .red
        }
    }
    
    private var finishStatusText: String {
        switch currentMatch.fixture.status.short {
        case "AET":
            return "FULL TIME (AET)"
        case "PEN":
            return "FULL TIME (Pens)"
        default:
            return "FULL TIME"
        }
    }
    
    private var shouldShowScoreBreakdown: Bool {
        // Show if halftime or fulltime scores exist
        currentMatch.score.halftime.home != nil || currentMatch.score.fulltime.home != nil
    }
    
    // MARK: - Events Loading & Error States
    
    private var loadingEventsView: some View {
        VStack(spacing: 16) {
            ProgressView()
            Text("Loading match events...")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    private func eventsErrorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 40))
                .foregroundColor(.orange)
            
            Text("Events Unavailable")
                .font(.headline)
            
            Text(message)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            
            Button("Retry") {
                Task {
                    await loadEvents()
                }
            }
            .font(.caption)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
    
    private var noEventsView: some View {
        VStack(spacing: 16) {
            Image(systemName: "list.bullet")
                .font(.system(size: 40))
                .foregroundColor(.gray)
            
            Text("No Events Recorded")
                .font(.headline)
            
            Text("Match events will appear here during and after the game")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - Score Breakdown Row Component

struct ScoreBreakdownRow: View {
    let period: String
    let homeScore: Int
    let awayScore: Int
    let icon: String
    var isHighlight: Bool = false
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(isHighlight ? .orange : .secondary)
                .frame(width: 20)
            
            Text(period)
                .font(.subheadline)
                .foregroundColor(isHighlight ? .orange : .primary)
            
            Spacer()
            
            HStack(spacing: 16) {
                Text("\(homeScore)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .frame(width: 30)
                
                Text("-")
                    .foregroundColor(.secondary)
                
                Text("\(awayScore)")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .frame(width: 30)
            }
        }
    }
}

// MARK: - Stat Row Component

struct StatRow: View {
    let statName: String
    let homeValue: String
    let awayValue: String
    let homeTeam: String
    let awayTeam: String
    
    var body: some View {
        VStack(spacing: 8) {
            // Stat Name
            Text(statName)
                .font(.caption)
                .foregroundColor(.secondary)
            
            // Values with Progress Bar
            HStack(spacing: 8) {
                // Home Value
                Text(homeValue)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .frame(width: 50, alignment: .trailing)
                
                // Visual Bar
                GeometryReader { geometry in
                    HStack(spacing: 2) {
                        // Home bar
                        Rectangle()
                            .fill(Color.blue.opacity(0.3))
                            .frame(width: homeBarWidth(totalWidth: geometry.size.width))
                        
                        // Away bar
                        Rectangle()
                            .fill(Color.red.opacity(0.3))
                            .frame(width: awayBarWidth(totalWidth: geometry.size.width))
                    }
                }
                .frame(height: 8)
                .cornerRadius(4)
                
                // Away Value
                Text(awayValue)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .frame(width: 50, alignment: .leading)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func homeBarWidth(totalWidth: CGFloat) -> CGFloat {
        guard let homeNum = extractNumber(from: homeValue),
              let awayNum = extractNumber(from: awayValue) else {
            return totalWidth / 2
        }
        
        let total = homeNum + awayNum
        guard total > 0 else { return totalWidth / 2 }
        
        return totalWidth * CGFloat(homeNum / total)
    }
    
    private func awayBarWidth(totalWidth: CGFloat) -> CGFloat {
        guard let homeNum = extractNumber(from: homeValue),
              let awayNum = extractNumber(from: awayValue) else {
            return totalWidth / 2
        }
        
        let total = homeNum + awayNum
        guard total > 0 else { return totalWidth / 2 }
        
        return totalWidth * CGFloat(awayNum / total)
    }
    
    private func extractNumber(from value: String) -> Double? {
        // Remove percentage signs and convert to number
        let cleanValue = value.replacingOccurrences(of: "%", with: "")
        return Double(cleanValue)
    }
}

// MARK: - Match Event Row Component

struct MatchEventRow: View {
    let event: MatchEventTimeline
    let homeTeamId: Int
    let awayTeamId: Int
    
    private var isHomeTeamEvent: Bool {
        event.team.id == homeTeamId
    }
    
    var body: some View {
        HStack(spacing: 12) {
            // Time
            Text(event.displayTime)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.secondary)
                .frame(width: 40, alignment: .center)
            
            if isHomeTeamEvent {
                // Home team event (left side)
                HStack(spacing: 8) {
                    Text(event.icon)
                        .font(.title3)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.eventDescription)
                            .font(.subheadline)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                }
            } else {
                // Away team event (right side)
                HStack(spacing: 8) {
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(event.eventDescription)
                            .font(.subheadline)
                            .lineLimit(2)
                    }
                    
                    Text(event.icon)
                        .font(.title3)
                }
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray6))
        )
    }
}

#Preview {
    MatchDetailView(initialMatch: Match(
        id: 123,
        referee: "Test Referee",
        timezone: "UTC",
        date: "2025-11-01T15:00:00Z",
        timestamp: Int(Date().timeIntervalSince1970),
        fixture: Fixture(
            id: 123,
            referee: "Test Referee",
            timezone: "UTC",
            date: "2025-11-01T15:00:00Z",
            timestamp: Int(Date().timeIntervalSince1970),
            status: MatchStatus(long: "Match Finished", short: "FT", elapsed: nil)
        ),
        league: MatchLeague(
            id: 39,
            name: "Premier League",
            country: "England",
            logo: nil,
            flag: nil,
            season: 2025,
            round: "Regular Season - 10"
        ),
        teams: Teams(
            home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: true),
            away: TeamInfo(id: 40, name: "Liverpool", logo: nil, winner: false)
        ),
        goals: Goals(home: 2, away: 1),
        score: Score(
            halftime: Goals(home: 1, away: 0),
            fulltime: Goals(home: 2, away: 1),
            extratime: Goals(home: nil, away: nil),
            penalty: Goals(home: nil, away: nil)
        )
    ))
}

