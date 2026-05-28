//
//  CommentsView.swift
//  Banter
//
//  Reddit-style threaded comments view for banter moments
//

import SwiftUI

struct CommentsView: View {
    let banter: BanterMoment
    @StateObject private var commentManager = CommentManager.shared
    @State private var comments: [Comment] = []
    @State private var isLoading = true
    @State private var newCommentText = ""
    @State private var isPosting = false
    @State private var replyingTo: Comment? = nil
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Comments list
                if isLoading {
                    loadingView
                } else if comments.isEmpty {
                    emptyStateView
                } else {
                    commentsScrollView
                }
                
                Divider()
                
                // Comment input
                commentInputView
            }
            .navigationTitle("Comments")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .task {
                await loadComments()
            }
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading comments...")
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
            
            Text("No Comments Yet")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("Be the first to comment!")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
        }
    }
    
    // MARK: - Comments Scroll View
    
    private var commentsScrollView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(comments) { comment in
                    CommentCard(
                        comment: comment,
                        onReply: {
                            replyingTo = comment
                        },
                        onDelete: {
                            Task {
                                await deleteComment(comment)
                            }
                        }
                    )
                }
            }
            .padding()
        }
    }
    
    // MARK: - Comment Input
    
    private var commentInputView: some View {
        VStack(spacing: 8) {
            // Reply indicator
            if let replying = replyingTo {
                HStack {
                    Text("Replying to @\(replying.username)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Button("Cancel") {
                        replyingTo = nil
                    }
                    .font(.caption)
                }
                .padding(.horizontal)
                .padding(.top, 8)
            }
            
            // Input field
            HStack(spacing: 12) {
                TextField("Add a comment...", text: $newCommentText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...4)
                
                Button {
                    Task {
                        await postComment()
                    }
                } label: {
                    if isPosting {
                        ProgressView()
                            .frame(width: 24, height: 24)
                    } else {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title2)
                            .foregroundColor(newCommentText.isEmpty ? .gray : .blue)
                    }
                }
                .disabled(newCommentText.isEmpty || isPosting)
            }
            .padding()
        }
        .background(Color(.secondarySystemGroupedBackground))
    }
    
    // MARK: - Actions
    
    private func loadComments() async {
        isLoading = true
        do {
            comments = try await commentManager.fetchComments(banterId: banter.id.uuidString)
            isLoading = false
        } catch {
            print("❌ Failed to load comments: \(error)")
            isLoading = false
        }
    }
    
    private func postComment() async {
        guard !newCommentText.isEmpty else { return }
        
        isPosting = true
        do {
            _ = try await commentManager.postComment(
                banterId: banter.id.uuidString,
                content: newCommentText,
                parentCommentId: replyingTo?.id
            )
            
            newCommentText = ""
            replyingTo = nil
            
            // Reload comments
            await loadComments()
        } catch {
            print("❌ Failed to post comment: \(error)")
        }
        isPosting = false
    }
    
    private func deleteComment(_ comment: Comment) async {
        do {
            try await commentManager.deleteComment(
                commentId: comment.id,
                banterId: banter.id.uuidString
            )
            
            // Reload comments
            await loadComments()
        } catch {
            print("❌ Failed to delete comment: \(error)")
        }
    }
}

// MARK: - Comment Card

struct CommentCard: View {
    let comment: Comment
    let onReply: () -> Void
    let onDelete: () -> Void
    
    @StateObject private var commentManager = CommentManager.shared
    @State private var showReplies = false
    @State private var replies: [Comment] = []
    @State private var isLoadingReplies = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Comment content
            HStack(alignment: .top, spacing: 12) {
                // User avatar (initials)
                ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.2))
                        .frame(width: 40, height: 40)
                    
                    Text(String(comment.username.prefix(1).uppercased()))
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.blue)
                }
                
                // Comment text
                VStack(alignment: .leading, spacing: 6) {
                    // Username and time
                    HStack(spacing: 6) {
                        Text("@\(comment.username)")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        
                        Text("•")
                            .foregroundColor(.secondary)
                            .font(.caption)
                        
                        Text(comment.relativeTimeString)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        if comment.isEdited {
                            Text("(edited)")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Comment content
                    Text(comment.content)
                        .font(.body)
                        .foregroundColor(.primary)
                    
                    // Actions
                    HStack(spacing: 16) {
                        Button {
                            onReply()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "arrowshape.turn.up.left")
                                    .font(.caption)
                                Text("Reply")
                                    .font(.caption)
                            }
                            .foregroundColor(.secondary)
                        }
                        
                        if comment.replyCount > 0 {
                            Button {
                                if showReplies {
                                    showReplies = false
                                } else {
                                    Task {
                                        await loadReplies()
                                    }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: showReplies ? "chevron.up" : "chevron.down")
                                        .font(.caption)
                                    Text("\(comment.replyCount) \(comment.replyCount == 1 ? "reply" : "replies")")
                                        .font(.caption)
                                }
                                .foregroundColor(.blue)
                            }
                        }
                    }
                }
            }
            
            // Replies (if expanded)
            if showReplies && !replies.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(replies) { reply in
                        ReplyCard(reply: reply, onReply: onReply)
                            .padding(.leading, 52) // Indent replies
                    }
                }
            }
            
            if isLoadingReplies {
                HStack {
                    Spacer()
                    ProgressView()
                        .padding(.leading, 52)
                    Spacer()
                }
            }
        }
        .padding()
        .background(Color(.tertiarySystemGroupedBackground))
        .cornerRadius(12)
    }
    
    private func loadReplies() async {
        isLoadingReplies = true
        showReplies = true
        do {
            replies = try await commentManager.fetchReplies(parentCommentId: comment.id)
        } catch {
            print("❌ Failed to load replies: \(error)")
        }
        isLoadingReplies = false
    }
}

// MARK: - Reply Card

struct ReplyCard: View {
    let reply: Comment
    let onReply: () -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // User avatar (smaller)
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.2))
                    .frame(width: 32, height: 32)
                
                Text(String(reply.username.prefix(1).uppercased()))
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(.green)
            }
            
            // Reply text
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("@\(reply.username)")
                        .font(.caption)
                        .fontWeight(.semibold)
                    
                    Text("•")
                        .foregroundColor(.secondary)
                        .font(.caption2)
                    
                    Text(reply.relativeTimeString)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                
                Text(reply.content)
                    .font(.caption)
                    .foregroundColor(.primary)
            }
        }
        .padding(8)
        .background(Color(.tertiarySystemGroupedBackground).opacity(0.5))
        .cornerRadius(8)
    }
}

#Preview {
    CommentsView(banter: BanterMoment(
        rivalTeam: "Chelsea",
        score: "2-1",
        minute: 67,
        matchId: 123
    ))
}

