//
//  MatchTimelineView.swift
//  Banter
//
//  Created by Noah Guarini on 11/6/25.
//

import SwiftUI
import FirebaseFirestore

/// Displays a visual timeline of match events with tappable blips for banters
struct MatchTimelineView: View {
    let match: Match
    
    @State private var matchEvents: [MatchEvent] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedEvent: MatchEvent?
    @State private var showingEventBanters = false
    
    private let db = Firestore.firestore()
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Match header
                matchHeaderView
                
                if isLoading {
                    loadingView
                } else if let error = errorMessage {
                    errorView(error)
                } else if matchEvents.isEmpty {
                    emptyStateView
                } else {
                    ScrollView {
                        VStack(spacing: 24) {
                            // Visual timeline
                            timelineView
                            
                            // Event list
                            eventListView
                        }
                        .padding()
                    }
                }
            }
        }
        .navigationTitle("Match Timeline")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadMatchEvents()
        }
        .sheet(isPresented: $showingEventBanters) {
            if let event = selectedEvent {
                MomentGridView(matchEvent: event)
            }
        }
    }
    
    // MARK: - Match Header
    
    private var matchHeaderView: some View {
        VStack(spacing: 12) {
            // Teams
            HStack(spacing: 16) {
                // Home team
                VStack {
                    Text(match.teams.home.name)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    Text("(H)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                
                // Score
                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Text("\(match.goals.home ?? 0)")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        Text("-")
                            .font(.title)
                            .foregroundColor(.secondary)
                        Text("\(match.goals.away ?? 0)")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                    }
                    
                    Text(match.fixture.status.long)
                        .font(.caption)
                        .foregroundColor(match.fixture.status.short == "FT" ? .green : .orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(match.fixture.status.short == "FT" ? Color.green.opacity(0.1) : Color.orange.opacity(0.1))
                        .cornerRadius(4)
                }
                
                // Away team
                VStack {
                    Text(match.teams.away.name)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    Text("(A)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
            
            // Date & venue
            VStack(spacing: 4) {
                Text(formattedDate(match.date))
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                if let referee = match.referee {
                    Text(referee)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Timeline View
    
    private var timelineView: some View {
        VStack(spacing: 8) {
            Text("Match Timeline")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Background line
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 4)
                        .cornerRadius(2)
                    
                    // Event blips
                    ForEach(matchEvents) { event in
                        TimelineBlip(
                            event: event,
                            matchDuration: 90,
                            totalWidth: geometry.size.width
                        )
                        .onTapGesture {
                            selectedEvent = event
                            showingEventBanters = true
                        }
                    }
                }
            }
            .frame(height: 60)
            
            // Timeline labels
            HStack {
                Text("0'")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("45'")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("90'")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    // MARK: - Event List
    
    private var eventListView: some View {
        VStack(spacing: 12) {
            Text("All Events")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            ForEach(matchEvents.sorted(by: { $0.minute > $1.minute })) { event in
                EventCard(event: event)
                    .onTapGesture {
                        selectedEvent = event
                        showingEventBanters = true
                    }
            }
        }
    }
    
    // MARK: - Loading & Empty States
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading timeline...")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            Spacer()
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Text("📋")
                .font(.system(size: 64))
            
            Text("No Events Yet")
                .font(.title2)
                .fontWeight(.bold)
            
            Text(match.fixture.status.short == "NS" ? 
                 "This match hasn't started yet." : 
                 "No key events recorded for this match.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Spacer()
        }
    }
    
    private func errorView(_ message: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            
            Text("⚠️")
                .font(.system(size: 64))
            
            Text("Error")
                .font(.title2)
                .fontWeight(.bold)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button("Try Again") {
                Task {
                    await loadMatchEvents()
                }
            }
            .buttonStyle(.bordered)
            
            Spacer()
        }
    }
    
    // MARK: - Data Loading
    
    private func loadMatchEvents() async {
        isLoading = true
        errorMessage = nil
        
        do {
            let snapshot = try await db.collection("matchEvents")
                .whereField("matchId", isEqualTo: match.fixture.id)
                .order(by: "minute", descending: false)
                .getDocuments()
            
            matchEvents = snapshot.documents.compactMap { doc in
                MatchEvent(from: doc.data())
            }
            
            print("✅ Loaded \(matchEvents.count) events for match \(match.fixture.id)")
            isLoading = false
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
            print("❌ Failed to load match events: \(error)")
        }
    }
    
    private func formattedDate(_ dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: dateString) else { return dateString }
        
        let displayFormatter = DateFormatter()
        displayFormatter.dateStyle = .medium
        displayFormatter.timeStyle = .short
        return displayFormatter.string(from: date)
    }
}

// MARK: - Timeline Blip

struct TimelineBlip: View {
    let event: MatchEvent
    let matchDuration: Int
    let totalWidth: CGFloat
    
    var body: some View {
        VStack(spacing: 4) {
            // Event icon/indicator
            ZStack {
                Circle()
                    .fill(event.eventColor)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle()
                            .stroke(Color.white, lineWidth: 2)
                    )
                    .shadow(radius: 2)
                
                if event.banterCount > 0 {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Text("\(event.banterCount)")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundColor(.white)
                        )
                        .offset(x: 12, y: -12)
                }
            }
            
            // Minute label
            Text("\(event.minute)'")
                .font(.caption2)
                .fontWeight(.semibold)
                .foregroundColor(event.eventColor)
        }
        .offset(x: calculateXPosition())
    }
    
    private func calculateXPosition() -> CGFloat {
        let percentage = CGFloat(event.minute) / CGFloat(matchDuration)
        return totalWidth * percentage - 12 // Center the blip
    }
}

// MARK: - Event Card

struct EventCard: View {
    let event: MatchEvent
    
    var body: some View {
        HStack(spacing: 12) {
            // Minute badge
            VStack {
                Text("\(event.minute)'")
                    .font(.headline)
                    .fontWeight(.bold)
                
                Text(event.eventIcon)
                    .font(.title3)
            }
            .frame(width: 60)
            .padding(.vertical, 8)
            .background(event.eventColor.opacity(0.1))
            .cornerRadius(8)
            
            // Event details
            VStack(alignment: .leading, spacing: 4) {
                Text(event.shortTitle)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(event.eventColor)
                
                Text(event.description)
                    .font(.subheadline)
                    .lineLimit(2)
                
                if event.banterCount > 0 {
                    HStack(spacing: 4) {
                        Image(systemName: "bubble.left.fill")
                            .font(.caption2)
                        Text("\(event.banterCount) banter\(event.banterCount == 1 ? "" : "s")")
                            .font(.caption2)
                    }
                    .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Chevron
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}

// MARK: - Preview

#Preview {
    NavigationView {
        MatchTimelineView(
            match: Match(
                id: 123,
                referee: "Mike Dean",
                timezone: "UTC",
                date: "2025-11-06T15:00:00Z",
                timestamp: Int(Date().timeIntervalSince1970),
                fixture: Fixture(
                    id: 123,
                    referee: "Mike Dean",
                    timezone: "UTC",
                    date: "2025-11-06T15:00:00Z",
                    timestamp: Int(Date().timeIntervalSince1970),
                    status: MatchStatus(long: "Match Finished", short: "FT", elapsed: 90)
                ),
                league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: "", flag: "", season: 2025, round: "Regular Season - 11"),
                teams: Teams(
                    home: TeamInfo(id: 42, name: "Arsenal", logo: "", winner: true),
                    away: TeamInfo(id: 49, name: "Chelsea", logo: "", winner: false)
                ),
                goals: Goals(home: 2, away: 1),
                score: Score(
                    halftime: Goals(home: 1, away: 0),
                    fulltime: Goals(home: 2, away: 1),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            )
        )
    }
}

