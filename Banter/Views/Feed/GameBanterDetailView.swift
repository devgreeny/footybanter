//
//  GameBanterDetailView.swift
//  Banter
//
//  Unified view: Each moment has banters carousel + mini thread
//

import SwiftUI
import FirebaseFirestore
import Combine

struct GameBanterDetailView: View {
    let game: GameWithBanters
    
    @StateObject private var viewModel = GameBanterDetailViewModel()
    @StateObject private var liveMonitor = LiveMatchMonitor.shared
    @State private var currentMatch: Match
    @State private var selectedMoment: GameMoment?  // Used as sheet item
    
    init(game: GameWithBanters) {
        self.game = game
        self._currentMatch = State(initialValue: game.match)
    }
    
    /// Create a MatchEvent from a GameMoment for the camera view
    private func createMatchEvent(from moment: GameMoment) -> MatchEvent? {
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print("🔄 createMatchEvent CALLED:")
        print("   moment.id: \(moment.id)")
        print("   moment.minute: \(moment.minute)")
        print("   moment.label: \(moment.label)")
        
        // Pre-match moments don't have an event
        guard moment.minute > 0 else {
            print("   ⚠️ RETURNING NIL - minute is 0 (pre-match)")
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            return nil
        }
        
        // Determine event type from moment type
        let eventType: BanterEventType
        switch moment.momentType {
        case .goal: eventType = .goal
        case .redCard: eventType = .card
        case .fullTime: eventType = .finalWhistle
        default: eventType = .goal // Default for other match events
        }
        
        // Use the score at the time of the moment (stored in GameMoment)
        let event = MatchEvent(
            id: moment.id,
            matchId: moment.matchId,
            timestamp: Date(), // Use current time for the event
            minute: moment.minute,
            eventType: eventType,
            description: moment.eventDescription ?? moment.label,
            homeScore: moment.homeScore,
            awayScore: moment.awayScore
        )
        
        print("   ✅ Created event with minute: \(event.minute), id: \(event.id)")
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        return event
    }
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // Compact Header
                    compactHeader
                    
                    // Moments
                    if viewModel.isLoading {
                        loadingView
                    } else if viewModel.moments.isEmpty {
                        emptyView
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(viewModel.moments) { moment in
                                MomentSection(
                                    moment: moment,
                                    match: currentMatch,
                                    friendUserIds: viewModel.friendUserIds,
                                    friends: viewModel.friends,
                                    onPostBanter: { moment in
                                        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                                        print("📷 MOMENT SELECTED FOR BANTER:")
                                        print("   moment.id: \(moment.id)")
                                        print("   moment.minute: \(moment.minute)")
                                        print("   moment.label: \(moment.label)")
                                        print("   moment.momentType: \(moment.momentType)")
                                        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                                        // Set selectedMoment to trigger sheet(item:)
                                        self.selectedMoment = moment
                                    }
                                )
                            }
                        }
                        .padding(.top, 12)
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    // Toolbar camera opens for the first moment (pre-match by default)
                    selectedMoment = viewModel.moments.first
                } label: {
                    Image(systemName: "camera")
                        .font(.body)
                }
            }
        }
        .task {
            await viewModel.loadMoments(for: game.id, match: currentMatch)
            liveMonitor.startMonitoring()
        }
        .onChange(of: liveMonitor.refreshCounter) { _, _ in
            updateLiveMatchData()
        }
        .sheet(item: $selectedMoment) { moment in
            // Using sheet(item:) ensures moment is captured correctly when sheet opens
            let matchEvent = createMatchEvent(from: moment)
            BanterCameraView(
                matchEvent: matchEvent,
                match: currentMatch,
                targetFriendNames: []
            )
        }
        .refreshable {
            await viewModel.loadMoments(for: game.id, match: currentMatch)
        }
    }
    
    // MARK: - Compact Header
    
    private var compactHeader: some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                TeamLogo(logoURL: currentMatch.teams.home.logo, size: 40)
                Text(currentMatch.teams.home.name)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            
            VStack(spacing: 2) {
                if currentMatch.fixture.status.isPending {
                    Text(formatMatchDate(currentMatch.timestamp))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Text(formatMatchTime(currentMatch.timestamp))
                        .font(.title3)
                        .fontWeight(.bold)
                } else {
                    let home = currentMatch.goals.home ?? 0
                    let away = currentMatch.goals.away ?? 0
                    Text("\(home) - \(away)")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    if currentMatch.fixture.status.isLive {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 6, height: 6)
                            Text(currentMatch.displayMinute)
                                .font(.caption2)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.red)
                    } else if currentMatch.fixture.status.isFinished {
                        Text("FT")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            VStack(spacing: 4) {
                TeamLogo(logoURL: currentMatch.teams.away.logo, size: 40)
                Text(currentMatch.teams.away.name)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading...")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(height: 200)
    }
    
    private var emptyView: some View {
        VStack(spacing: 16) {
            Text("No activity yet")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Button {
                // Default to pre-match when no moments exist
                selectedMoment = viewModel.moments.first
            } label: {
                Text("Be the first to post")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.blue)
            }
        }
        .frame(height: 200)
    }
    
    private func formatMatchDate(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: date)
    }
    
    private func formatMatchTime(_ timestamp: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
    
    private func updateLiveMatchData() {
        if let liveMatch = liveMonitor.liveMatches.first(where: { $0.id == game.id }) {
            currentMatch = liveMatch
        }
    }
}

// MARK: - Moment Section

struct MomentSection: View {
    let moment: GameMoment
    let match: Match
    let friendUserIds: Set<String>
    let friends: [Friend]
    let onPostBanter: (GameMoment) -> Void
    
    @State private var isExpanded = true
    @State private var showFriendsOnly = true  // Default to Friends
    @State private var comments: [MomentComment] = []
    @State private var newCommentText = ""
    @State private var selectedGifUrl: String? = nil
    @State private var isLoadingComments = true
    @State private var isSending = false
    @State private var showMentionPicker = false
    @State private var showGifPicker = false
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    private var friendBanters: [BanterMoment] {
        // Friends tab: Show banters from friends AND your own posts
        moment.banters.filter { banter in
            let posterId = banter.userId ?? ""
            return friendUserIds.contains(posterId) || posterId == currentUserId
        }
    }
    
    private var publicBanters: [BanterMoment] {
        // Public tab: Show ALL banters (everyone), sorted by voteScore
        moment.banters.sorted { $0.voteScore > $1.voteScore }
    }
    
    private var displayedBanters: [BanterMoment] {
        if showFriendsOnly {
            return friendBanters
        }
        // Public only (sorted by votes)
        return publicBanters
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Section Header
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(width: 16)
                    
                    Text(moment.label)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                    
                    Spacer()
                    
                    let totalActivity = moment.banterCount + comments.count
                    if totalActivity > 0 {
                        Text("\(totalActivity)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
            
            if isExpanded {
                VStack(spacing: 0) {
                    // Friends / Public toggle (Friends first, default selected)
                    if !moment.banters.isEmpty {
                        HStack(spacing: 0) {
                            // Friends button (first, default)
                            Button {
                                showFriendsOnly = true
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Friends")
                                    if !friendBanters.isEmpty {
                                        Text("(\(friendBanters.count))")
                                    }
                                }
                                .font(.caption)
                                .fontWeight(showFriendsOnly ? .semibold : .regular)
                                .foregroundColor(showFriendsOnly ? .primary : .secondary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(showFriendsOnly ? Color(.tertiarySystemGroupedBackground) : Color.clear)
                                .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                            
                            // Public button (second)
                            Button {
                                showFriendsOnly = false
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Public")
                                    if !publicBanters.isEmpty {
                                        Text("(\(publicBanters.count))")
                                    }
                                }
                                .font(.caption)
                                .fontWeight(showFriendsOnly ? .regular : .semibold)
                                .foregroundColor(showFriendsOnly ? .secondary : .primary)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(showFriendsOnly ? Color.clear : Color(.tertiarySystemGroupedBackground))
                                .cornerRadius(14)
                            }
                            .buttonStyle(.plain)
                            
                            Spacer()
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                    }
                    
                    // Large Photo Carousel
                    if displayedBanters.isEmpty && !moment.banters.isEmpty && showFriendsOnly {
                        // No friends posted, showing friends only
                        VStack(spacing: 8) {
                            Text("No friends have posted yet")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Button {
                                onPostBanter(moment)
                            } label: {
                                Text("Be the first")
                                    .font(.caption)
                                    .foregroundColor(.blue)
                            }
                        }
                        .frame(height: 120)
                    } else if displayedBanters.isEmpty {
                        // No banters at all
                        Button {
                            onPostBanter(moment)
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: "camera")
                                    .font(.title2)
                                    .foregroundColor(.secondary)
                                Text("Post banter")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 120)
                            .background(Color(.tertiarySystemGroupedBackground))
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal)
                    } else {
                        // Large carousel
                        TabView {
                            ForEach(displayedBanters, id: \.id) { banter in
                                LargeBanterCard(
                                    banter: banter,
                                    isFriend: friendUserIds.contains(banter.userId ?? ""),
                                    homeTeamLogo: match.teams.home.logo,
                                    awayTeamLogo: match.teams.away.logo
                                )
                            }
                        }
                        .tabViewStyle(.page(indexDisplayMode: .automatic))
                        .frame(height: 320)
                    }
                    
                    Divider()
                        .padding(.horizontal)
                        .padding(.top, 8)
                    
                    // Mini Thread
                    VStack(spacing: 0) {
                        if isLoadingComments {
                            HStack {
                                ProgressView()
                                    .scaleEffect(0.7)
                                Spacer()
                            }
                            .padding()
                        } else {
                            ForEach(comments) { comment in
                                MiniThreadRow(comment: comment)
                            }
                        }
                        
                        // Comment input with @ mention
                        commentInput
                    }
                }
                .background(Color(.secondarySystemGroupedBackground))
            }
        }
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .padding(.horizontal)
        .task {
            await loadComments()
        }
        .sheet(isPresented: $showMentionPicker) {
            mentionPickerSheet
        }
    }
    
    // MARK: - Comment Input
    
    private var commentInput: some View {
        VStack(spacing: 8) {
            // Selected GIF preview
            if let gifUrl = selectedGifUrl {
                HStack {
                    CompactGifView(url: gifUrl)
                        .frame(maxWidth: 120, maxHeight: 80)
                    
                    Button {
                        selectedGifUrl = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal)
            }
            
            HStack(spacing: 10) {
                // @ mention button
                Button {
                    showMentionPicker = true
                } label: {
                    Text("@")
                        .font(.body)
                        .fontWeight(.semibold)
                        .foregroundColor(.blue)
                        .frame(width: 28, height: 28)
                }
                
                // GIF button
                Button {
                    showGifPicker = true
                } label: {
                    Image(systemName: "photo.badge.plus")
                        .font(.body)
                        .foregroundColor(.blue)
                        .frame(width: 28, height: 28)
                }
                
                TextField("Add comment...", text: $newCommentText)
                    .font(.subheadline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .cornerRadius(18)
                    .onChange(of: newCommentText) { _, newValue in
                        // Check for @ trigger
                        if newValue.hasSuffix("@") {
                            showMentionPicker = true
                        }
                    }
                
                // Send button (show if there's text OR gif)
                if !newCommentText.isEmpty || selectedGifUrl != nil {
                    Button {
                        Task { await postComment() }
                    } label: {
                        if isSending {
                            ProgressView()
                                .frame(width: 28, height: 28)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundColor(.blue)
                        }
                    }
                    .disabled(isSending)
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 10)
        .sheet(isPresented: $showGifPicker) {
            GiphyPickerView { url in
                selectedGifUrl = url
            }
        }
    }
    
    // MARK: - Mention Picker
    
    private var mentionPickerSheet: some View {
        NavigationView {
            List {
                if friends.isEmpty {
                    Text("No friends to tag")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(friends) { friend in
                        Button {
                            insertMention(friend)
                        } label: {
                            HStack(spacing: 12) {
                                // Team logo placeholder
                                Circle()
                                    .fill(Color.blue.opacity(0.2))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Text(friend.selectedTeamName.prefix(2))
                                            .font(.caption2)
                                            .fontWeight(.bold)
                                            .foregroundColor(.blue)
                                    )
                                
                                Text("@\(friend.username)")
                                    .font(.body)
                                    .foregroundColor(.primary)
                                
                                Spacer()
                                
                                Text(friend.selectedTeamName)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Tag a friend")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showMentionPicker = false
                    }
                }
            }
        }
    }
    
    private func insertMention(_ friend: Friend) {
        // Remove trailing @ if present
        if newCommentText.hasSuffix("@") {
            newCommentText = String(newCommentText.dropLast())
        }
        newCommentText += "@\(friend.username) "
        showMentionPicker = false
    }
    
    private func loadComments() async {
        isLoadingComments = true
        
        do {
            let db = Firestore.firestore()
            let snapshot = try await db.collection("momentComments")
                .whereField("momentId", isEqualTo: moment.id)
                .order(by: "timestamp", descending: false)
                .limit(to: 50)
                .getDocuments()
            
            comments = snapshot.documents.compactMap { doc in
                MomentComment(from: doc.data(), id: doc.documentID)
            }
        } catch {
            print("Failed to load comments: \(error)")
        }
        
        isLoadingComments = false
    }
    
    private func postComment() async {
        // Require either text or GIF
        guard !newCommentText.isEmpty || selectedGifUrl != nil else { return }
        guard let userId = FirebaseManager.shared.currentUserId else { return }
        
        isSending = true
        
        let username = UserPreferences.shared.username ?? "user"
        var userTeamLogo: String? = nil
        
        if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
            userTeamLogo = await fetchTeamLogo(teamId: profile.mainTeam.id)
        }
        
        // Parse mentions
        let mentionedUsernames = MomentComment.parseMentions(from: newCommentText)
        
        let comment = MomentComment(
            id: UUID().uuidString,
            momentId: moment.id,
            matchId: match.id,
            userId: userId,
            username: username,
            userTeamLogo: userTeamLogo,
            content: newCommentText,
            gifUrl: selectedGifUrl,
            mentionedUsernames: mentionedUsernames,
            timestamp: Date()
        )
        
        do {
            let db = Firestore.firestore()
            try await db.collection("momentComments")
                .document(comment.id)
                .setData(comment.toFirestoreData())
            
            comments.append(comment)
            newCommentText = ""
            selectedGifUrl = nil
        } catch {
            print("Failed to post comment: \(error)")
        }
        
        isSending = false
    }
    
    private func fetchTeamLogo(teamId: Int) async -> String? {
        let db = Firestore.firestore()
        
        let snapshot = try? await db.collection("matches")
            .whereField("homeTeamId", isEqualTo: teamId)
            .limit(to: 1)
            .getDocuments()
        
        if let doc = snapshot?.documents.first,
           let logo = doc.data()["homeTeamLogo"] as? String {
            return logo
        }
        
        let awaySnapshot = try? await db.collection("matches")
            .whereField("awayTeamId", isEqualTo: teamId)
            .limit(to: 1)
            .getDocuments()
        
        if let doc = awaySnapshot?.documents.first,
           let logo = doc.data()["awayTeamLogo"] as? String {
            return logo
        }
        
        return nil
    }
}

// MARK: - Large Banter Card (for carousel)

struct LargeBanterCard: View {
    let banter: BanterMoment
    let isFriend: Bool
    var homeTeamLogo: String? = nil
    var awayTeamLogo: String? = nil
    
    @State private var backPhoto: UIImage?
    @State private var frontPhoto: UIImage?
    @State private var isSwapped = false
    @State private var userTeamLogo: String?
    
    private var mainPhoto: UIImage? {
        isSwapped ? frontPhoto : backPhoto
    }
    
    private var pipPhoto: UIImage? {
        isSwapped ? backPhoto : frontPhoto
    }
    
    var body: some View {
        ZStack {
            // Main photo
            if let image = mainPhoto {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(height: 320)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color(.tertiarySystemGroupedBackground))
                    .frame(height: 320)
                    .overlay(ProgressView())
            }
            
            // Top-left: PIP
            VStack {
                HStack(alignment: .top) {
                    // Front photo PIP - tap to swap
                    if let pip = pipPhoto {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                isSwapped.toggle()
                            }
                        } label: {
                            Image(uiImage: pip)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 90, height: 120)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.white, lineWidth: 2)
                                )
                                .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Spacer()
                }
                .padding(12)
                
                Spacer()
            }
            
            // Bottom overlay with user info, caption, and score prediction
            VStack {
                Spacer()
                
                VStack(alignment: .leading, spacing: 6) {
                    // Username row with team logo + score prediction on right
                    HStack(spacing: 8) {
                        if let logoURL = userTeamLogo {
                            TeamLogo(logoURL: logoURL, size: 22)
                        }
                        
                        Text("@\(banter.username ?? "user")")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                        
                        if isFriend {
                            Text("Friend")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue)
                                .cornerRadius(4)
                        }
                        
                        Spacer()
                        
                        // Score badge - show actual score for in-game moments, prediction for pre-match
                        if banter.minute > 0 {
                            // In-game moment: show actual match score at that moment
                            HStack(spacing: 4) {
                                if let homeLogo = homeTeamLogo {
                                    TeamLogo(logoURL: homeLogo, size: 16)
                                }
                                
                                Text(banter.score)
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                
                                if let awayLogo = awayTeamLogo {
                                    TeamLogo(logoURL: awayLogo, size: 16)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.green.opacity(0.7))
                            .cornerRadius(6)
                        } else if let prediction = banter.scorePrediction, !prediction.isEmpty {
                            // Pre-match: show user's predicted score
                            HStack(spacing: 4) {
                                if let homeLogo = homeTeamLogo {
                                    TeamLogo(logoURL: homeLogo, size: 16)
                                }
                                
                                Text(prediction)
                                    .font(.caption)
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                
                                if let awayLogo = awayTeamLogo {
                                    TeamLogo(logoURL: awayLogo, size: 16)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.5))
                            .cornerRadius(6)
                        }
                    }
                    
                    // Caption
                    if let caption = banter.caption, !caption.isEmpty {
                        Text(caption)
                            .font(.subheadline)
                            .foregroundColor(.white)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.7)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .cornerRadius(12)
        .padding(.horizontal)
        .task {
            backPhoto = await banter.loadBackPhoto()
            frontPhoto = await banter.loadFrontPhoto()
            userTeamLogo = await fetchUserTeamLogo()
        }
    }
    
    private func fetchUserTeamLogo() async -> String? {
        guard let userId = banter.userId else { return nil }
        
        if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
            let db = Firestore.firestore()
            
            let homeSnapshot = try? await db.collection("matches")
                .whereField("homeTeamId", isEqualTo: profile.mainTeam.id)
                .limit(to: 1)
                .getDocuments()
            
            if let doc = homeSnapshot?.documents.first,
               let logo = doc.data()["homeTeamLogo"] as? String {
                return logo
            }
            
            let awaySnapshot = try? await db.collection("matches")
                .whereField("awayTeamId", isEqualTo: profile.mainTeam.id)
                .limit(to: 1)
                .getDocuments()
            
            if let doc = awaySnapshot?.documents.first,
               let logo = doc.data()["awayTeamLogo"] as? String {
                return logo
            }
        }
        
        return nil
    }
}

// MARK: - Mini Thread Row

struct MiniThreadRow: View {
    let comment: MomentComment
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Team logo
            if let logoURL = comment.userTeamLogo {
                TeamLogo(logoURL: logoURL, size: 24)
            } else {
                Circle()
                    .fill(Color(.tertiarySystemGroupedBackground))
                    .frame(width: 24, height: 24)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("@\(comment.username)")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    Text(comment.relativeTimeString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                // Content with highlighted mentions (if any text)
                if comment.hasText {
                    Text(comment.attributedContent)
                        .font(.subheadline)
                        .foregroundColor(.primary)
                }
                
                // GIF (compact display, left-aligned)
                if let gifUrl = comment.gifUrl, comment.hasGif {
                    HStack {
                        CompactGifView(url: gifUrl)
                        Spacer()
                    }
                }
            }
            
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

// MARK: - Moment Comment Model

struct MomentComment: Identifiable {
    let id: String
    let momentId: String
    let matchId: Int
    let userId: String
    let username: String
    let userTeamLogo: String?
    let content: String
    let gifUrl: String?  // Optional GIF URL
    let mentionedUsernames: [String]
    let timestamp: Date
    
    var hasGif: Bool { gifUrl != nil && !(gifUrl?.isEmpty ?? true) }
    var hasText: Bool { !content.isEmpty }
    
    var relativeTimeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: timestamp, relativeTo: Date())
    }
    
    var attributedContent: AttributedString {
        var result = AttributedString(content)
        
        for username in mentionedUsernames {
            let mention = "@\(username)"
            if let range = result.range(of: mention) {
                result[range].foregroundColor = .blue
                result[range].font = .subheadline.bold()
            }
        }
        
        return result
    }
    
    static func parseMentions(from content: String) -> [String] {
        let pattern = "@(\\w+)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return []
        }
        
        let range = NSRange(content.startIndex..., in: content)
        let matches = regex.matches(in: content, options: [], range: range)
        
        return matches.compactMap { match -> String? in
            guard let usernameRange = Range(match.range(at: 1), in: content) else {
                return nil
            }
            return String(content[usernameRange])
        }
    }
    
    init(id: String, momentId: String, matchId: Int, userId: String, username: String, userTeamLogo: String?, content: String, gifUrl: String? = nil, mentionedUsernames: [String] = [], timestamp: Date) {
        self.id = id
        self.momentId = momentId
        self.matchId = matchId
        self.userId = userId
        self.username = username
        self.userTeamLogo = userTeamLogo
        self.content = content
        self.gifUrl = gifUrl
        self.mentionedUsernames = mentionedUsernames
        self.timestamp = timestamp
    }
    
    init?(from data: [String: Any], id: String) {
        guard let momentId = data["momentId"] as? String,
              let matchId = data["matchId"] as? Int,
              let userId = data["userId"] as? String,
              let username = data["username"] as? String,
              let content = data["content"] as? String else {
            return nil
        }
        
        let timestamp: Date
        if let ts = data["timestamp"] as? Timestamp {
            timestamp = ts.dateValue()
        } else {
            timestamp = Date()
        }
        
        self.id = id
        self.momentId = momentId
        self.matchId = matchId
        self.userId = userId
        self.username = username
        self.userTeamLogo = data["userTeamLogo"] as? String
        self.content = content
        self.gifUrl = data["gifUrl"] as? String
        self.mentionedUsernames = data["mentionedUsernames"] as? [String] ?? []
        self.timestamp = timestamp
    }
    
    func toFirestoreData() -> [String: Any] {
        var data: [String: Any] = [
            "momentId": momentId,
            "matchId": matchId,
            "userId": userId,
            "username": username,
            "content": content,
            "mentionedUsernames": mentionedUsernames,
            "timestamp": Timestamp(date: timestamp)
        ]
        
        if let logo = userTeamLogo {
            data["userTeamLogo"] = logo
        }
        
        if let gif = gifUrl {
            data["gifUrl"] = gif
        }
        
        return data
    }
}

// MARK: - Banter Full Screen View

struct BanterFullScreenView: View {
    let banter: BanterMoment
    @Environment(\.dismiss) var dismiss
    
    @State private var backPhoto: UIImage?
    @State private var frontPhoto: UIImage?
    @State private var userTeamLogo: String?
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Main photo
            if let photo = backPhoto {
                Image(uiImage: photo)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
            
            // Top row: PIP + Close button + Score prediction
            VStack {
                HStack(alignment: .top) {
                    // Front photo PIP
                    if let front = frontPhoto {
                        Image(uiImage: front)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 110, height: 147)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.white, lineWidth: 3)
                            )
                            .shadow(color: .black.opacity(0.4), radius: 8, x: 0, y: 4)
                    }
                    
                    Spacer()
                    
                    // Close button only at top right
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(12)
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }
                }
                .padding()
                
                Spacer()
            }
            
            // Bottom info
            VStack {
                Spacer()
                
                VStack(alignment: .leading, spacing: 10) {
                    // Username with team logo + score prediction on right
                    HStack(spacing: 10) {
                        if let logoURL = userTeamLogo {
                            TeamLogo(logoURL: logoURL, size: 28)
                        }
                        
                        Text("@\(banter.username ?? "user")")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                        
                        Spacer()
                        
                        // Score badge - show actual score for in-game moments, prediction for pre-match
                        if banter.minute > 0 {
                            // In-game moment: show actual match score
                            Text(banter.score)
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.green.opacity(0.7))
                                .cornerRadius(8)
                        } else if let prediction = banter.scorePrediction, !prediction.isEmpty {
                            // Pre-match: show user's prediction
                            Text(prediction)
                                .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.5))
                                .cornerRadius(8)
                        }
                    }
                    
                    // Caption
                    if let caption = banter.caption, !caption.isEmpty {
                        Text(caption)
                            .font(.body)
                            .foregroundColor(.white)
                    }
                    
                    // Time + votes
                    HStack {
                        Text(banter.relativeTimeString)
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.7))
                        
                        Spacer()
                        
                        VoteButtons(banter: banter)
                    }
                }
                .padding()
                .background(
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.8)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
        .task {
            backPhoto = await banter.loadBackPhoto()
            frontPhoto = await banter.loadFrontPhoto()
            userTeamLogo = await fetchUserTeamLogo()
        }
    }
    
    private func fetchUserTeamLogo() async -> String? {
        guard let userId = banter.userId else { return nil }
        
        if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
            let db = Firestore.firestore()
            
            let homeSnapshot = try? await db.collection("matches")
                .whereField("homeTeamId", isEqualTo: profile.mainTeam.id)
                .limit(to: 1)
                .getDocuments()
            
            if let doc = homeSnapshot?.documents.first,
               let logo = doc.data()["homeTeamLogo"] as? String {
                return logo
            }
            
            let awaySnapshot = try? await db.collection("matches")
                .whereField("awayTeamId", isEqualTo: profile.mainTeam.id)
                .limit(to: 1)
                .getDocuments()
            
            if let doc = awaySnapshot?.documents.first,
               let logo = doc.data()["awayTeamLogo"] as? String {
                return logo
            }
        }
        
        return nil
    }
}

// MARK: - ViewModel

@MainActor
class GameBanterDetailViewModel: ObservableObject {
    @Published var moments: [GameMoment] = []
    @Published var isLoading = true
    @Published var friendUserIds: Set<String> = []
    @Published var friends: [Friend] = []
    @Published var totalBanters: Int = 0
    
    private let db = Firestore.firestore()
    
    func loadMoments(for matchId: Int, match: Match) async {
        isLoading = true
        
        await loadFriends()
        
        do {
            let banterSnapshot = try await db.collection("banterMoments")
                .whereField("matchId", isEqualTo: matchId)
                .order(by: "timestamp", descending: false)
                .getDocuments()
            
            let banters = banterSnapshot.documents.compactMap { doc in
                BanterMoment(from: doc.data())
            }
            
            totalBanters = banters.count
            
            let eventsSnapshot = try await db.collection("matchEvents")
                .whereField("matchId", isEqualTo: matchId)
                .order(by: "minute", descending: false)
                .getDocuments()
            
            let matchEvents = eventsSnapshot.documents.compactMap { doc in
                MatchEvent(from: doc.data())
            }
            
            moments = MomentGrouper.groupBantersIntoMoments(
                banters: banters,
                matchEvents: matchEvents,
                matchId: matchId,
                match: match
            )
            
            isLoading = false
            
        } catch {
            print("Failed to load moments: \(error)")
            isLoading = false
        }
    }
    
    private func loadFriends() async {
        guard let userId = FirebaseManager.shared.currentUserId else { return }
        
        do {
            let friendships = try await FirebaseManager.shared.fetchFriends(userId: userId)
            var loadedFriends: [Friend] = []
            
            for friendship in friendships {
                let userId1 = friendship["userId1"] as? String
                let userId2 = friendship["userId2"] as? String
                let friendId = userId1 == userId ? userId2 : userId1
                
                if let fId = friendId {
                    friendUserIds.insert(fId)
                    
                    // Load friend profile
                    if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: fId) {
                        loadedFriends.append(Friend(
                            id: fId,
                            username: profile.username,
                            selectedTeamId: profile.mainTeam.id,
                            selectedTeamName: profile.mainTeam.name
                        ))
                    }
                }
            }
            
            friends = loadedFriends
        } catch {
            print("Failed to load friends: \(error)")
        }
    }
}

#Preview {
    NavigationView {
        GameBanterDetailView(game: GameWithBanters(
            id: 123,
            match: Match(
                id: 123,
                referee: nil,
                timezone: "UTC",
                date: "2025-12-04",
                timestamp: Int(Date().timeIntervalSince1970),
                fixture: Fixture(
                    id: 123,
                    referee: nil,
                    timezone: nil,
                    date: nil,
                    timestamp: nil,
                    status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
                ),
                league: MatchLeague(
                    id: 39,
                    name: "Premier League",
                    country: "England",
                    logo: nil,
                    flag: nil,
                    season: 2025,
                    round: "Round 15"
                ),
                teams: Teams(
                    home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: nil),
                    away: TeamInfo(id: 47, name: "Tottenham", logo: nil, winner: nil)
                ),
                goals: Goals(home: nil, away: nil),
                score: Score(
                    halftime: Goals(home: nil, away: nil),
                    fulltime: Goals(home: nil, away: nil),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            ),
            banters: []
        ))
    }
}
