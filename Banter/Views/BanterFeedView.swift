//
//  BanterFeedView.swift
//  Banter
//
//  Created by Noah Guarini on 11/6/25.
//

import SwiftUI
import AVKit

/// Instagram-style chronological feed of all friend banters
struct BanterFeedView: View {
    @StateObject private var banterManager = BanterManager.shared
    @State private var banters: [BanterMoment] = []
    @State private var feedItems: [FeedItem] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedFilter: LeagueFilter = .all
    @State private var selectedBanter: BanterMoment?
    @State private var showingBanterDetail = false
    
    private let matchService = FirebaseMatchService.shared
    
    enum LeagueFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case premierLeague = "PL"
        case championsLeague = "UCL"
        case faCup = "FA Cup"
        case leagueCup = "LC"
        
        var id: String { rawValue }
        
        var leagueId: Int? {
            switch self {
            case .all: return nil
            case .premierLeague: return 39
            case .championsLeague: return 2
            case .faCup: return 45
            case .leagueCup: return 48
            }
        }
        
        var color: Color {
            switch self {
            case .all: return .gray
            case .premierLeague: return .purple
            case .championsLeague: return .blue
            case .faCup: return Color(red: 1.0, green: 0.84, blue: 0.0)
            case .leagueCup: return .teal
            }
        }
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Filter buttons
                    filterButtonsView
                    
                    // Feed
                    if isLoading {
                        loadingView
                    } else if let error = errorMessage {
                        errorView(error)
                    } else if banters.isEmpty {
                        emptyStateView
                    } else {
                        feedScrollView
                    }
                }
            }
            .navigationTitle("Banter Feed")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await loadBanters()
            }
            .task {
                await loadBanters()
            }
            .sheet(isPresented: $showingBanterDetail) {
                if let banter = selectedBanter {
                    BanterDetailView(banter: banter)
                }
            }
        }
    }
    
    // MARK: - Filter Buttons
    
    private var filterButtonsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(LeagueFilter.allCases) { filter in
                    FilterButton(
                        filter: filter,
                        isSelected: selectedFilter == filter
                    ) {
                        selectedFilter = filter
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
        }
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Feed Scroll View
    
    private var feedScrollView: some View {
        ScrollView {
            LazyVStack(spacing: 16) {
                ForEach(feedItems) { item in
                    switch item {
                    case .gameHeader(let match):
                        GameHeaderCard(match: match)
                    case .momentHeader(let event):
                        MomentHeaderCard(event: event)
                    case .banterGrid(let banters, _):
                        BanterGrid(banters: banters) { banter in
                            selectedBanter = banter
                            showingBanterDetail = true
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 8)
            .padding(.bottom)
        }
    }
    
    // MARK: - Loading & Empty States
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading feed...")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            Spacer()
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Text("🏟️")
                .font(.system(size: 64))
            
            Text("No Banters Yet")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Add friends to see their banters in your feed!")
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
                    await loadBanters()
                }
            }
            .buttonStyle(.bordered)
            
            Spacer()
        }
    }
    
    // MARK: - Data Loading
    
    private func loadBanters() async {
        print("🔄 [FEED] Starting to load banters...")
        isLoading = true
        errorMessage = nil
        
        do {
            print("🔄 [FEED] Calling fetchRecentBantersFromFriends...")
            banters = try await banterManager.fetchRecentBantersFromFriends(limit: 50)
            print("✅ [FEED] Loaded \(banters.count) banters successfully")
            
            // Group banters into feed items
            await buildFeedItems(from: banters)
            
            isLoading = false
        } catch {
            print("❌ [FEED] Error loading banters: \(error)")
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
    
    // MARK: - Feed Organization
    
    private func buildFeedItems(from banters: [BanterMoment]) async {
        print("🔄 [FEED] Building feed items from \(banters.count) banters...")
        
        var items: [FeedItem] = []
        var matchCache: [Int: FeedMatchInfo] = [:]
        
        // Group banters by match ID
        let bantersByMatch = Dictionary(grouping: banters) { $0.matchId }
        
        // Sort matches by timestamp (most recent first)
        let sortedMatchIds = bantersByMatch.keys.sorted { matchId1, matchId2 in
            let match1Banters = bantersByMatch[matchId1] ?? []
            let match2Banters = bantersByMatch[matchId2] ?? []
            let match1Time = match1Banters.first?.timestamp ?? Date.distantPast
            let match2Time = match2Banters.first?.timestamp ?? Date.distantPast
            return match1Time > match2Time
        }
        
        // Build feed items for each match
        for matchId in sortedMatchIds {
            guard let matchBanters = bantersByMatch[matchId] else { continue }
            
            // Fetch match details if not cached
            if matchCache[matchId] == nil {
                if let match = try? await matchService.fetchMatchById(matchId) {
                    matchCache[matchId] = FeedMatchInfo(
                        matchId: match.id,
                        homeTeam: match.teams.home.name,
                        awayTeam: match.teams.away.name,
                        homeScore: match.goals.home ?? 0,
                        awayScore: match.goals.away ?? 0,
                        status: match.fixture.status.short,
                        leagueName: match.league.name,
                        leagueId: match.league.id,
                        timestamp: Date(timeIntervalSince1970: TimeInterval(match.timestamp))
                    )
                }
            }
            
            // Add game header
            if let matchInfo = matchCache[matchId] {
                items.append(.gameHeader(match: matchInfo))
            }
            
            // Group banters by event ID within this match
            let bantersByEvent = Dictionary(grouping: matchBanters) { $0.matchEventId }
            
            // Sort events by timestamp
            let sortedEventIds = bantersByEvent.keys.sorted { eventId1, eventId2 in
                let event1Banters = bantersByEvent[eventId1] ?? []
                let event2Banters = bantersByEvent[eventId2] ?? []
                let event1Time = event1Banters.first?.eventTimestamp ?? event1Banters.first?.timestamp ?? Date.distantPast
                let event2Time = event2Banters.first?.eventTimestamp ?? event2Banters.first?.timestamp ?? Date.distantPast
                return event1Time < event2Time
            }
            
            // Add moment headers and banter carousels for each event
            for eventId in sortedEventIds {
                guard let eventBanters = bantersByEvent[eventId],
                      let firstBanter = eventBanters.first,
                      let eventId = firstBanter.matchEventId else {
                    continue
                }
                
                // Create moment header from banter info
                let eventInfo = FeedEventInfo(
                    matchEventId: eventId,
                    matchId: matchId,
                    minute: firstBanter.minute,
                    eventType: firstBanter.eventType ?? .goal,
                    description: firstBanter.eventDescription ?? "Match Event",
                    homeScore: parseScore(firstBanter.score).home,
                    awayScore: parseScore(firstBanter.score).away,
                    timestamp: firstBanter.eventTimestamp ?? firstBanter.timestamp
                )
                
                items.append(.momentHeader(event: eventInfo))
                
                // Add banter carousel with all banters for this event (sorted chronologically)
                let sortedBanters = eventBanters.sorted(by: { $0.timestamp < $1.timestamp })
                items.append(.banterGrid(banters: sortedBanters, eventId: eventId))
            }
        }
        
        feedItems = items
        print("✅ [FEED] Built \(items.count) feed items")
    }
    
    private func parseScore(_ scoreString: String) -> (home: Int, away: Int) {
        let components = scoreString.components(separatedBy: "-")
        let home = Int(components.first?.trimmingCharacters(in: .whitespaces) ?? "0") ?? 0
        let away = Int(components.last?.trimmingCharacters(in: .whitespaces) ?? "0") ?? 0
        return (home, away)
    }
}

// MARK: - Filter Button

struct FilterButton: View {
    let filter: BanterFeedView.LeagueFilter
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(filter.rawValue)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundColor(isSelected ? .white : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? filter.color : Color(.systemGray5))
                .cornerRadius(20)
        }
    }
}

// MARK: - Banter Feed Card

struct BanterFeedCard: View {
    let banter: BanterMoment
    
    @State private var thumbnailImage: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: Username and time
            HStack {
                if let username = banter.username {
                    Text("@\(username)")
                        .font(.headline)
                        .foregroundColor(.primary)
                } else {
                    Text("@anonymous")
                        .font(.headline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Text(timeAgoString(from: banter.timestamp))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Media content
            ZStack {
                if let image = thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 400)
                        .clipped()
                        .cornerRadius(12)
                } else if isLoading {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 400)
                        .cornerRadius(12)
                        .overlay(
                            ProgressView()
                        )
                } else {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 400)
                        .cornerRadius(12)
                        .overlay(
                            Image(systemName: banter.mediaType == .video ? "video.slash" : "photo")
                                .font(.largeTitle)
                                .foregroundColor(.secondary)
                        )
                }
                
                // Video play indicator
                if banter.mediaType == .video {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.white)
                        .shadow(radius: 4)
                }
            }
            
            // Caption
            if let caption = banter.caption, !caption.isEmpty {
                Text(caption)
                    .font(.body)
                    .foregroundColor(.primary)
            }
            
            // Match context
            HStack(spacing: 4) {
                Text(banter.rivalTeam)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("•")
                    .foregroundColor(.secondary)
                
                Text(banter.score)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text("•")
                    .foregroundColor(.secondary)
                
                Text("\(banter.minute)'")
                    .font(.subheadline)
                
                if let eventType = banter.eventType {
                    Text("•")
                        .foregroundColor(.secondary)
                    
                    Text(eventType.rawValue.uppercased())
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(eventColor(for: eventType))
                }
            }
            .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        .task {
            await loadThumbnail()
        }
    }
    
    private func loadThumbnail() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            if banter.mediaType == .photo, let urlString = banter.frontPhotoUrl {
                thumbnailImage = try await FirebaseStorageManager.shared.downloadPhoto(from: urlString)
            } else if banter.mediaType == .video, let _ = banter.videoUrl {
                // For video, we could extract first frame, but for now just show play icon
                thumbnailImage = nil
            }
        } catch {
            print("❌ Failed to load thumbnail: \(error)")
        }
    }
    
    private func timeAgoString(from date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        
        if interval < 60 {
            return "Just now"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            return "\(minutes)m"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h"
        } else {
            let days = Int(interval / 86400)
            return "\(days)d"
        }
    }
    
    private func eventColor(for eventType: BanterEventType) -> Color {
        switch eventType {
        case .goal: return .green
        case .card: return .red
        case .substitution: return .blue
        case .var_: return .purple
        case .finalWhistle: return .gray
        }
    }
}

// MARK: - Preview

#Preview {
    BanterFeedView()
}

