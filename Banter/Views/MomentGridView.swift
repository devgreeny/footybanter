//
//  MomentGridView.swift
//  Banter
//
//  Created by Noah Guarini on 11/6/25.
//

import SwiftUI
import AVKit

/// Displays a grid of all friend banters for a specific match event
struct MomentGridView: View {
    let matchEvent: MatchEvent
    
    @StateObject private var banterManager = BanterManager.shared
    @State private var banters: [BanterMoment] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    
    // Grid layout
    let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground)
                    .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    // Event header
                    eventHeaderView
                    
                    // Banters grid or empty state
                    if isLoading {
                        loadingView
                    } else if let error = errorMessage {
                        errorView(error)
                    } else if banters.isEmpty {
                        emptyStateView
                    } else {
                        bantersGridView
                    }
                }
            }
            .navigationTitle("Banters")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await loadBanters()
                startRealTimeListener()
            }
            .onDisappear {
                banterManager.stopListening()
            }
        }
    }
    
    // MARK: - Event Header
    
    private var eventHeaderView: some View {
        VStack(spacing: 8) {
            // Event icon and type
            HStack {
                Text(matchEvent.eventIcon)
                    .font(.title)
                
                Text(matchEvent.shortTitle)
                    .font(.headline)
                    .foregroundColor(matchEvent.eventColor)
            }
            
            // Event description
            Text(matchEvent.description)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            // Score
            Text("\(matchEvent.homeScore) - \(matchEvent.awayScore)")
                .font(.title2)
                .fontWeight(.bold)
            
            // Banter count
            Text("\(banters.count) banter\(banters.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Banters Grid
    
    private var bantersGridView: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(banters) { banter in
                    NavigationLink(destination: BanterDetailView(banter: banter)) {
                        BanterThumbnailCard(banter: banter)
                    }
                }
            }
            .padding()
        }
    }
    
    // MARK: - Loading & Empty States
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading banters...")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            Spacer()
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Text("😴")
                .font(.system(size: 64))
            
            Text("No Banters Yet")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Be the first to react to this moment!")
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
        isLoading = true
        errorMessage = nil
        
        do {
            banters = try await banterManager.fetchBantersForEvent(matchEventId: matchEvent.id)
            isLoading = false
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }
    
    private func startRealTimeListener() {
        banterManager.listenForEventBanters(matchEventId: matchEvent.id) { updatedBanters in
            self.banters = updatedBanters
        }
    }
}

// MARK: - Banter Thumbnail Card

struct BanterThumbnailCard: View {
    let banter: BanterMoment
    
    @State private var thumbnailImage: UIImage?
    @State private var isLoading = true
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Media thumbnail
            ZStack {
                if let image = thumbnailImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 200)
                        .clipped()
                        .cornerRadius(12)
                } else if isLoading {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 200)
                        .cornerRadius(12)
                        .overlay(
                            ProgressView()
                        )
                } else {
                    Rectangle()
                        .fill(Color(.systemGray5))
                        .frame(height: 200)
                        .cornerRadius(12)
                        .overlay(
                            Image(systemName: banter.mediaType == .video ? "video.slash" : "photo")
                                .font(.title)
                                .foregroundColor(.secondary)
                        )
                }
                
                // Video indicator
                if banter.mediaType == .video {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Image(systemName: "play.circle.fill")
                                .font(.largeTitle)
                                .foregroundColor(.white)
                                .shadow(radius: 4)
                            Spacer()
                        }
                        Spacer()
                    }
                }
                
                // Username badge
                VStack {
                    HStack {
                        if let username = banter.username {
                            Text("@\(username)")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.ultraThinMaterial)
                                .cornerRadius(8)
                        }
                        Spacer()
                    }
                    Spacer()
                }
                .padding(8)
            }
            
            // Caption (if any)
            if let caption = banter.caption, !caption.isEmpty {
                Text(caption)
                    .font(.caption)
                    .lineLimit(2)
                    .foregroundColor(.primary)
            }
            
            // Timestamp
            Text(timeAgoString(from: banter.timestamp))
                .font(.caption2)
                .foregroundColor(.secondary)
        }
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
                // For video, we'd extract the first frame or use a placeholder
                // For now, we'll just show the play icon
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
            return "\(minutes)m ago"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            return "\(hours)h ago"
        } else {
            let days = Int(interval / 86400)
            return "\(days)d ago"
        }
    }
}

// MARK: - Banter Detail View

struct BanterDetailView: View {
    let banter: BanterMoment
    
    @State private var frontPhoto: UIImage?
    @State private var backPhoto: UIImage?
    @State private var videoPlayer: AVPlayer?
    @State private var isLoading = true
    @State private var viewingStartTime: Date?
    @State private var hasViewedMinimumTime = false
    
    // Minimum viewing time for forced viewing
    private let minimumPhotoViewTime: TimeInterval = 3.0
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if banter.mediaType == .photo {
                photoContentView
            } else {
                videoContentView
            }
            
            // Close button (disabled until minimum time)
            VStack {
                HStack {
                    Spacer()
                    Button {
                        // Dismiss
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title)
                            .foregroundColor(hasViewedMinimumTime ? .white : .gray)
                    }
                    .disabled(!hasViewedMinimumTime)
                    .padding()
                }
                Spacer()
            }
        }
        .navigationBarHidden(true)
        .task {
            viewingStartTime = Date()
            await loadMedia()
            startViewingTimer()
        }
    }
    
    private var photoContentView: some View {
        TabView {
            if let front = frontPhoto {
                Image(uiImage: front)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
            
            if let back = backPhoto {
                Image(uiImage: back)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
    }
    
    private var videoContentView: some View {
        Group {
            if let player = videoPlayer {
                VideoPlayer(player: player)
                    .onAppear {
                        player.play()
                    }
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
    }
    
    private func loadMedia() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            if banter.mediaType == .photo {
                if let frontUrl = banter.frontPhotoUrl {
                    frontPhoto = try await FirebaseStorageManager.shared.downloadPhoto(from: frontUrl)
                }
                if let backUrl = banter.backPhotoUrl {
                    backPhoto = try await FirebaseStorageManager.shared.downloadPhoto(from: backUrl)
                }
            } else if banter.mediaType == .video, let videoUrl = banter.videoUrl {
                if let url = URL(string: videoUrl) {
                    videoPlayer = AVPlayer(url: url)
                }
            }
        } catch {
            print("❌ Failed to load media: \(error)")
        }
    }
    
    private func startViewingTimer() {
        if banter.mediaType == .photo {
            // For photos, enable close button after 3 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + minimumPhotoViewTime) {
                hasViewedMinimumTime = true
            }
        } else {
            // For videos, enable close button after video duration
            if let duration = banter.videoDuration {
                DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
                    hasViewedMinimumTime = true
                }
            } else {
                // If no duration specified, default to video length (10-20 seconds)
                DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
                    hasViewedMinimumTime = true
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    MomentGridView(
        matchEvent: MatchEvent(
            id: "123_goal_45_0",
            matchId: 123,
            timestamp: Date(),
            minute: 45,
            eventType: .goal,
            description: "Goal by Bukayo Saka, Assisted by Havertz (Arsenal 1 Chelsea 0)",
            teamId: 42,
            teamName: "Arsenal",
            player: "Bukayo Saka",
            assist: "Kai Havertz",
            homeScore: 1,
            awayScore: 0,
            banterCount: 5
        )
    )
}


