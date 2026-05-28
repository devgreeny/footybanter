//
//  GameThreadView.swift
//  Banter
//
//  Chat-style game thread for match discussions with friends
//

import SwiftUI

struct GameThreadView: View {
    let match: Match
    
    @StateObject private var threadManager = GameThreadManager.shared
    @State private var messages: [GameThreadMessage] = []
    @State private var newMessageText = ""
    @State private var isLoading = true
    @State private var isSending = false
    @State private var taggableFriends: [Friend] = []
    @State private var showMentionPicker = false
    @State private var mentionSearchText = ""
    @Environment(\.dismiss) var dismiss
    
    private var isThreadActive: Bool {
        threadManager.isThreadActive(match: match)
    }
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Match header
                matchHeader
                
                Divider()
                
                // Thread status
                if !isThreadActive {
                    inactiveThreadBanner
                }
                
                // Messages
                if isLoading {
                    loadingView
                } else if messages.isEmpty {
                    emptyStateView
                } else {
                    messagesScrollView
                }
                
                // Input (only if thread is active)
                if isThreadActive {
                    Divider()
                    messageInputView
                }
            }
            .navigationTitle("Game Thread")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadThread()
            }
            .onDisappear {
                threadManager.stopListening(matchId: match.id)
            }
            .sheet(isPresented: $showMentionPicker) {
                mentionPickerSheet
            }
        }
    }
    
    // MARK: - Match Header
    
    private var matchHeader: some View {
        HStack(spacing: 16) {
            // Home team
            VStack(spacing: 4) {
                TeamLogo(logoURL: match.teams.home.logo, size: 36)
                Text(match.teams.home.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            
            // Score
            VStack(spacing: 2) {
                if match.fixture.status.isPending {
                    Text("vs")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                } else {
                    let home = match.goals.home ?? 0
                    let away = match.goals.away ?? 0
                    Text("\(home) - \(away)")
                        .font(.title2)
                        .fontWeight(.bold)
                }
                
                // Status
                if match.fixture.status.isLive {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 6, height: 6)
                        Text(match.displayMinute)
                            .font(.caption2)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.red)
                } else if match.fixture.status.isFinished {
                    Text("FT")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text(formatKickoffTime())
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            // Away team
            VStack(spacing: 4) {
                TeamLogo(logoURL: match.teams.away.logo, size: 36)
                Text(match.teams.away.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Inactive Thread Banner
    
    private var inactiveThreadBanner: some View {
        HStack {
            Image(systemName: "clock")
                .foregroundColor(.orange)
            Text("This thread is no longer active")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.orange.opacity(0.1))
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading thread...")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            Spacer()
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer()
            
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 60))
                .foregroundColor(.secondary)
            
            Text("Start the Conversation!")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("Be the first to share your thoughts on this match")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            if !taggableFriends.isEmpty {
                HStack(spacing: -8) {
                    ForEach(taggableFriends.prefix(5)) { friend in
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.2))
                                .frame(width: 32, height: 32)
                            Text(String(friend.username.prefix(1).uppercased()))
                                .font(.caption)
                                .fontWeight(.bold)
                                .foregroundColor(.blue)
                        }
                    }
                    if taggableFriends.count > 5 {
                        ZStack {
                            Circle()
                                .fill(Color.gray.opacity(0.2))
                                .frame(width: 32, height: 32)
                            Text("+\(taggableFriends.count - 5)")
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundColor(.gray)
                        }
                    }
                }
                
                Text("\(taggableFriends.count) friend\(taggableFriends.count == 1 ? "" : "s") watching")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Messages Scroll View
    
    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(messages) { message in
                        MessageBubble(
                            message: message,
                            isCurrentUser: message.userId == currentUserId,
                            homeTeamName: match.teams.home.name,
                            awayTeamName: match.teams.away.name,
                            onDelete: {
                                Task {
                                    await deleteMessage(message)
                                }
                            }
                        )
                        .id(message.id)
                    }
                }
                .padding()
            }
            .onChange(of: messages.count) { _, _ in
                // Scroll to bottom when new messages arrive
                if let lastMessage = messages.last {
                    withAnimation {
                        proxy.scrollTo(lastMessage.id, anchor: .bottom)
                    }
                }
            }
        }
    }
    
    // MARK: - Message Input
    
    private var messageInputView: some View {
        VStack(spacing: 8) {
            // Mention suggestions
            if showMentionPicker && !filteredMentionFriends.isEmpty {
                mentionSuggestionsView
            }
            
            // Input field
            HStack(spacing: 12) {
                // @ button for mentions
                Button {
                    showMentionPicker = true
                } label: {
                    Image(systemName: "at")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
                
                TextField("Share your thoughts...", text: $newMessageText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)
                    .onChange(of: newMessageText) { _, newValue in
                        checkForMentionTrigger(newValue)
                    }
                
                Button {
                    Task {
                        await sendMessage()
                    }
                } label: {
                    if isSending {
                        ProgressView()
                            .frame(width: 24, height: 24)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundColor(newMessageText.isEmpty ? .gray : .blue)
                    }
                }
                .disabled(newMessageText.isEmpty || isSending)
            }
            .padding()
        }
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Mention Suggestions
    
    private var filteredMentionFriends: [Friend] {
        if mentionSearchText.isEmpty {
            return taggableFriends
        }
        return taggableFriends.filter { friend in
            friend.username.lowercased().contains(mentionSearchText.lowercased())
        }
    }
    
    private var mentionSuggestionsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filteredMentionFriends.prefix(5)) { friend in
                    Button {
                        insertMention(friend)
                    } label: {
                        HStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .fill(Color.blue.opacity(0.2))
                                    .frame(width: 24, height: 24)
                                Text(String(friend.username.prefix(1).uppercased()))
                                    .font(.caption2)
                                    .fontWeight(.bold)
                                    .foregroundColor(.blue)
                            }
                            Text("@\(friend.username)")
                                .font(.caption)
                                .fontWeight(.medium)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(.systemGray5))
                        .cornerRadius(16)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
        }
        .frame(height: 40)
    }
    
    // MARK: - Mention Picker Sheet
    
    private var mentionPickerSheet: some View {
        NavigationView {
            List {
                if taggableFriends.isEmpty {
                    Text("No friends watching this match")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(taggableFriends) { friend in
                        Button {
                            insertMention(friend)
                            showMentionPicker = false
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(Color.blue.opacity(0.2))
                                        .frame(width: 40, height: 40)
                                    Text(String(friend.username.prefix(1).uppercased()))
                                        .font(.headline)
                                        .fontWeight(.bold)
                                        .foregroundColor(.blue)
                                }
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("@\(friend.username)")
                                        .font(.body)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    Text(friend.selectedTeamName)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            } 
                        }
                    }
                }
            }
            .navigationTitle("Tag a Friend")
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
    
    // MARK: - Actions
    
    private func loadThread() async {
        isLoading = true
        
        // Load friends watching this match
        do {
            taggableFriends = try await threadManager.fetchFriendsForMatch(
                matchId: match.id,
                homeTeamName: match.teams.home.name,
                awayTeamName: match.teams.away.name
            )
        } catch {
            print("❌ Failed to load friends: \(error)")
        }
        
        // Start listening for messages
        threadManager.startListening(matchId: match.id) { newMessages in
            messages = newMessages
            if isLoading {
                isLoading = false
            }
        }
    }
    
    private func sendMessage() async {
        guard !newMessageText.isEmpty else { return }
        
        isSending = true
        
        // Parse mentions from message
        let mentionedUsernames = GameThreadMessage.parseMentions(from: newMessageText)
        
        do {
            _ = try await threadManager.postMessage(
                matchId: match.id,
                content: newMessageText,
                mentionedUsernames: mentionedUsernames
            )
            
            newMessageText = ""
        } catch {
            print("❌ Failed to send message: \(error)")
        }
        
        isSending = false
    }
    
    private func deleteMessage(_ message: GameThreadMessage) async {
        do {
            try await threadManager.deleteMessage(
                messageId: message.id,
                matchId: match.id
            )
        } catch {
            print("❌ Failed to delete message: \(error)")
        }
    }
    
    private func checkForMentionTrigger(_ text: String) {
        // Check if user just typed @
        if text.hasSuffix("@") {
            mentionSearchText = ""
            showMentionPicker = true
        } else if let atIndex = text.lastIndex(of: "@") {
            let afterAt = String(text[text.index(after: atIndex)...])
            if !afterAt.contains(" ") && !afterAt.isEmpty {
                mentionSearchText = afterAt
            } else {
                mentionSearchText = ""
            }
        }
    }
    
    private func insertMention(_ friend: Friend) {
        // Find and replace partial mention or just append
        if let atIndex = newMessageText.lastIndex(of: "@") {
            let beforeAt = String(newMessageText[..<atIndex])
            newMessageText = beforeAt + "@\(friend.username) "
        } else {
            newMessageText += "@\(friend.username) "
        }
        
        showMentionPicker = false
        mentionSearchText = ""
    }
    
    private func formatKickoffTime() -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
        let formatter = DateFormatter()
        formatter.dateFormat = "EEE HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Message Bubble

struct MessageBubble: View {
    let message: GameThreadMessage
    let isCurrentUser: Bool
    let homeTeamName: String
    let awayTeamName: String
    let onDelete: () -> Void
    
    @State private var showDeleteConfirm = false
    
    private var teamColor: Color {
        guard let teamName = message.userTeamName else {
            return .gray
        }
        
        if teamName == homeTeamName {
            return .blue
        } else if teamName == awayTeamName {
            return .red
        } else {
            return .purple  // Neutral/hatewatch
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isCurrentUser {
                Spacer(minLength: 60)
            }
            
            if !isCurrentUser {
                // Avatar
                ZStack {
                    Circle()
                        .fill(teamColor.opacity(0.2))
                        .frame(width: 36, height: 36)
                    Text(String(message.username.prefix(1).uppercased()))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(teamColor)
                }
            }
            
            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                // Username and team badge
                if !isCurrentUser {
                    HStack(spacing: 6) {
                        Text("@\(message.username)")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.primary)
                        
                        if let teamName = message.userTeamName {
                            Text(teamName)
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(teamColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(teamColor.opacity(0.15))
                                .cornerRadius(4)
                        }
                    }
                }
                
                // Message content with highlighted mentions
                Text(attributedContent)
                    .font(.body)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(isCurrentUser ? Color.blue : Color(.systemGray5))
                    .foregroundColor(isCurrentUser ? .white : .primary)
                    .cornerRadius(16)
                
                // Timestamp
                Text(message.relativeTimeString)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .contextMenu {
                if isCurrentUser {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
            
            if isCurrentUser {
                // Avatar
                ZStack {
                    Circle()
                        .fill(teamColor.opacity(0.2))
                        .frame(width: 36, height: 36)
                    Text(String(message.username.prefix(1).uppercased()))
                        .font(.subheadline)
                        .fontWeight(.bold)
                        .foregroundColor(teamColor)
                }
            }
            
            if !isCurrentUser {
                Spacer(minLength: 60)
            }
        }
        .alert("Delete Message?", isPresented: $showDeleteConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {
                onDelete()
            }
        } message: {
            Text("This cannot be undone.")
        }
    }
    
    private var attributedContent: AttributedString {
        var result = AttributedString(message.content)
        
        // Highlight @mentions
        for username in message.mentionedUsernames {
            let mention = "@\(username)"
            if let range = result.range(of: mention) {
                result[range].foregroundColor = isCurrentUser ? .white.opacity(0.9) : .blue
                result[range].font = .body.bold()
            }
        }
        
        return result
    }
}

// MARK: - Embedded Game Thread View (for inline display)

struct EmbeddedGameThreadView: View {
    let match: Match
    
    @StateObject private var threadManager = GameThreadManager.shared
    @State private var messages: [GameThreadMessage] = []
    @State private var newMessageText = ""
    @State private var isLoading = true
    @State private var isSending = false
    @State private var taggableFriends: [Friend] = []
    @State private var showMentionPicker = false
    @State private var mentionSearchText = ""
    
    private var isThreadActive: Bool {
        threadManager.isThreadActive(match: match)
    }
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            
            // Messages area (fixed height for inline display)
            if isLoading {
                loadingView
            } else if messages.isEmpty {
                emptyStateView
            } else {
                messagesView
            }
            
            // Input (only if thread is active)
            if isThreadActive {
                Divider()
                messageInputView
            } else {
                inactiveThreadBanner
            }
        }
        .frame(minHeight: 300)
        .task {
            await loadThread()
        }
        .onDisappear {
            threadManager.stopListening(matchId: match.id)
        }
        .sheet(isPresented: $showMentionPicker) {
            mentionPickerSheet
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
            Text("Loading thread...")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.top, 8)
            Spacer()
        }
        .frame(height: 200)
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Spacer()
            
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 36))
                .foregroundColor(.secondary)
            
            Text("Start the Conversation!")
                .font(.subheadline)
                .fontWeight(.semibold)
            
            Text("Chat with friends watching this match")
                .font(.caption)
                .foregroundColor(.secondary)
            
            if !taggableFriends.isEmpty {
                Text("\(taggableFriends.count) friend\(taggableFriends.count == 1 ? "" : "s") watching")
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
            
            Spacer()
        }
        .frame(height: 200)
    }
    
    // MARK: - Messages View
    
    private var messagesView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(messages.suffix(50)) { message in
                        CompactMessageBubble(
                            message: message,
                            isCurrentUser: message.userId == currentUserId,
                            homeTeamName: match.teams.home.name,
                            awayTeamName: match.teams.away.name
                        )
                        .id(message.id)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .frame(height: 250)
            .onChange(of: messages.count) { _, _ in
                if let lastMessage = messages.last {
                    withAnimation {
                        proxy.scrollTo(lastMessage.id, anchor: .bottom)
                    }
                }
            }
        }
    }
    
    // MARK: - Inactive Thread Banner
    
    private var inactiveThreadBanner: some View {
        HStack {
            Image(systemName: "clock")
                .foregroundColor(.secondary)
            Text("Thread closed (match ended)")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 12)
    }
    
    // MARK: - Message Input
    
    private var messageInputView: some View {
        VStack(spacing: 8) {
            // Mention suggestions
            if showMentionPicker && !filteredMentionFriends.isEmpty {
                mentionSuggestionsView
            }
            
            // Input field
            HStack(spacing: 10) {
                // @ button for mentions
                Button {
                    showMentionPicker = true
                } label: {
                    Image(systemName: "at")
                        .font(.body)
                        .foregroundColor(.blue)
                }
                
                TextField("Say something...", text: $newMessageText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...3)
                    .onChange(of: newMessageText) { _, newValue in
                        checkForMentionTrigger(newValue)
                    }
                
                Button {
                    Task {
                        await sendMessage()
                    }
                } label: {
                    if isSending {
                        ProgressView()
                            .frame(width: 20, height: 20)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title3)
                            .foregroundColor(newMessageText.isEmpty ? .gray : .blue)
                    }
                }
                .disabled(newMessageText.isEmpty || isSending)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }
    
    // MARK: - Mention Suggestions
    
    private var filteredMentionFriends: [Friend] {
        if mentionSearchText.isEmpty {
            return taggableFriends
        }
        return taggableFriends.filter { friend in
            friend.username.lowercased().contains(mentionSearchText.lowercased())
        }
    }
    
    private var mentionSuggestionsView: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(filteredMentionFriends.prefix(5)) { friend in
                    Button {
                        insertMention(friend)
                    } label: {
                        Text("@\(friend.username)")
                            .font(.caption)
                            .fontWeight(.medium)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(.systemGray5))
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
        }
        .frame(height: 32)
    }
    
    // MARK: - Mention Picker Sheet
    
    private var mentionPickerSheet: some View {
        NavigationView {
            List {
                if taggableFriends.isEmpty {
                    Text("No friends watching this match")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(taggableFriends) { friend in
                        Button {
                            insertMention(friend)
                            showMentionPicker = false
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(Color.blue.opacity(0.2))
                                        .frame(width: 36, height: 36)
                                    Text(String(friend.username.prefix(1).uppercased()))
                                        .font(.subheadline)
                                        .fontWeight(.bold)
                                        .foregroundColor(.blue)
                                }
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("@\(friend.username)")
                                        .font(.body)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)
                                    
                                    Text(friend.selectedTeamName)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Tag a Friend")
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
    
    // MARK: - Actions
    
    private func loadThread() async {
        isLoading = true
        
        // Load friends watching this match
        do {
            taggableFriends = try await threadManager.fetchFriendsForMatch(
                matchId: match.id,
                homeTeamName: match.teams.home.name,
                awayTeamName: match.teams.away.name
            )
        } catch {
            print("❌ Failed to load friends: \(error)")
        }
        
        // Start listening for messages
        threadManager.startListening(matchId: match.id) { newMessages in
            messages = newMessages
            if isLoading {
                isLoading = false
            }
        }
        
        // Safety timeout - stop loading after 3 seconds regardless
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if isLoading {
                print("⚠️ Embedded game thread loading timeout - forcing load complete")
                isLoading = false
            }
        }
    }
    
    private func sendMessage() async {
        guard !newMessageText.isEmpty else { return }
        
        isSending = true
        
        let mentionedUsernames = GameThreadMessage.parseMentions(from: newMessageText)
        
        do {
            _ = try await threadManager.postMessage(
                matchId: match.id,
                content: newMessageText,
                mentionedUsernames: mentionedUsernames
            )
            
            newMessageText = ""
        } catch {
            print("❌ Failed to send message: \(error)")
        }
        
        isSending = false
    }
    
    private func checkForMentionTrigger(_ text: String) {
        if text.hasSuffix("@") {
            mentionSearchText = ""
            showMentionPicker = true
        } else if let atIndex = text.lastIndex(of: "@") {
            let afterAt = String(text[text.index(after: atIndex)...])
            if !afterAt.contains(" ") && !afterAt.isEmpty {
                mentionSearchText = afterAt
            } else {
                mentionSearchText = ""
            }
        }
    }
    
    private func insertMention(_ friend: Friend) {
        if let atIndex = newMessageText.lastIndex(of: "@") {
            let beforeAt = String(newMessageText[..<atIndex])
            newMessageText = beforeAt + "@\(friend.username) "
        } else {
            newMessageText += "@\(friend.username) "
        }
        
        showMentionPicker = false
        mentionSearchText = ""
    }
}

// MARK: - Compact Message Bubble (for embedded view)

struct CompactMessageBubble: View {
    let message: GameThreadMessage
    let isCurrentUser: Bool
    let homeTeamName: String
    let awayTeamName: String
    
    private var teamColor: Color {
        guard let teamName = message.userTeamName else {
            return .gray
        }
        
        if teamName == homeTeamName {
            return .blue
        } else if teamName == awayTeamName {
            return .red
        } else {
            return .purple
        }
    }
    
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            if isCurrentUser {
                Spacer(minLength: 40)
            }
            
            if !isCurrentUser {
                // Small avatar
                ZStack {
                    Circle()
                        .fill(teamColor.opacity(0.2))
                        .frame(width: 28, height: 28)
                    Text(String(message.username.prefix(1).uppercased()))
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundColor(teamColor)
                }
            }
            
            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 2) {
                if !isCurrentUser {
                    Text("@\(message.username)")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                }
                
                Text(attributedContent)
                    .font(.subheadline)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(isCurrentUser ? Color.blue : Color(.systemGray5))
                    .foregroundColor(isCurrentUser ? .white : .primary)
                    .cornerRadius(14)
                
                Text(message.relativeTimeString)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            
            if !isCurrentUser {
                Spacer(minLength: 40)
            }
        }
    }
    
    private var attributedContent: AttributedString {
        var result = AttributedString(message.content)
        
        for username in message.mentionedUsernames {
            let mention = "@\(username)"
            if let range = result.range(of: mention) {
                result[range].foregroundColor = isCurrentUser ? .white.opacity(0.9) : .blue
                result[range].font = .subheadline.bold()
            }
        }
        
        return result
    }
}

#Preview {
    GameThreadView(match: Match(
        id: 123,
        referee: nil,
        timezone: "UTC",
        date: "2025-12-15",
        timestamp: Int(Date().timeIntervalSince1970),
        fixture: Fixture(
            id: 123,
            referee: nil,
            timezone: nil,
            date: nil,
            timestamp: nil,
            status: MatchStatus(long: "In Play", short: "1H", elapsed: 35)
        ),
        league: MatchLeague(
            id: 39,
            name: "Premier League",
            country: "England",
            logo: nil,
            flag: nil,
            season: 2025,
            round: "Round 16"
        ),
        teams: Teams(
            home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: nil),
            away: TeamInfo(id: 47, name: "Tottenham", logo: nil, winner: nil)
        ),
        goals: Goals(home: 2, away: 1),
        score: Score(
            halftime: Goals(home: 1, away: 1),
            fulltime: Goals(home: nil, away: nil),
            extratime: Goals(home: nil, away: nil),
            penalty: Goals(home: nil, away: nil)
        )
    ))
}

