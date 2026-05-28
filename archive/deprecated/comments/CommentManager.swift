//
//  CommentManager.swift
//  Banter
//
//  Manages comments on banter moments with threading support
//

import Foundation
import Combine
import FirebaseFirestore
import FirebaseAuth

@MainActor
class CommentManager: ObservableObject {
    static let shared = CommentManager()
    
    @Published var comments: [String: [Comment]] = [:] // banterId -> comments
    @Published var replyThreads: [String: [Comment]] = [:] // parentCommentId -> replies
    @Published var isLoading = false
    
    private let db = Firestore.firestore()
    private var commentListeners: [ListenerRegistration] = []
    
    private init() {}
    
    // MARK: - Post Comment
    
    /// Post a new comment on a banter
    func postComment(banterId: String, content: String, parentCommentId: String? = nil) async throws -> Comment {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw CommentError.notAuthenticated
        }
        
        // Get username
        let username = UserPreferences.shared.username ?? "Anonymous"
        
        // Create comment
        let comment = Comment(
            banterId: banterId,
            userId: userId,
            username: username,
            content: content,
            parentCommentId: parentCommentId
        )
        
        // Save to Firestore
        let commentData = comment.toFirestoreData()
        try await db.collection("comments").document(comment.id).setData(commentData)
        
        // Update banter's comment count
        try await updateBanterCommentCount(banterId: banterId)
        
        // If this is a reply, update parent comment's reply count
        if let parentId = parentCommentId {
            try await incrementParentReplyCount(commentId: parentId)
        }
        
        // Add to local cache
        if parentCommentId == nil {
            // Top-level comment
            if comments[banterId] == nil {
                comments[banterId] = []
            }
            comments[banterId]?.insert(comment, at: 0)
        } else {
            // Reply
            if replyThreads[parentCommentId!] == nil {
                replyThreads[parentCommentId!] = []
            }
            replyThreads[parentCommentId!]?.append(comment)
        }
        
        print("✅ Comment posted on banter \(banterId)")
        return comment
    }
    
    // MARK: - Fetch Comments
    
    /// Fetch all comments for a banter
    func fetchComments(banterId: String) async throws -> [Comment] {
        print("📥 Fetching comments for banter: \(banterId)")
        
        // Fetch top-level comments only
        let snapshot = try await db.collection("comments")
            .whereField("banterId", isEqualTo: banterId)
            .whereField("parentCommentId", isEqualTo: NSNull())
            .order(by: "timestamp", descending: true)
            .getDocuments()
        
        let fetchedComments = snapshot.documents.compactMap { doc in
            Comment(from: doc.data(), id: doc.documentID)
        }
        
        // Update local cache
        comments[banterId] = fetchedComments
        
        print("✅ Fetched \(fetchedComments.count) top-level comments")
        return fetchedComments
    }
    
    /// Fetch replies for a specific comment
    func fetchReplies(parentCommentId: String) async throws -> [Comment] {
        print("📥 Fetching replies for comment: \(parentCommentId)")
        
        let snapshot = try await db.collection("comments")
            .whereField("parentCommentId", isEqualTo: parentCommentId)
            .order(by: "timestamp", descending: false)  // Replies oldest first
            .getDocuments()
        
        let replies = snapshot.documents.compactMap { doc in
            Comment(from: doc.data(), id: doc.documentID)
        }
        
        // Update local cache
        replyThreads[parentCommentId] = replies
        
        print("✅ Fetched \(replies.count) replies")
        return replies
    }
    
    // MARK: - Edit Comment
    
    /// Edit an existing comment
    func editComment(commentId: String, newContent: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw CommentError.notAuthenticated
        }
        
        // Fetch comment to verify ownership
        let doc = try await db.collection("comments").document(commentId).getDocument()
        guard let commentData = doc.data(),
              let commentUserId = commentData["userId"] as? String,
              commentUserId == userId else {
            throw CommentError.unauthorized
        }
        
        // Update comment
        try await db.collection("comments").document(commentId).updateData([
            "content": newContent,
            "isEdited": true,
            "editedAt": Timestamp(date: Date())
        ])
        
        print("✅ Comment edited: \(commentId)")
    }
    
    // MARK: - Delete Comment
    
    /// Delete a comment
    func deleteComment(commentId: String, banterId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw CommentError.notAuthenticated
        }
        
        // Fetch comment to verify ownership
        let doc = try await db.collection("comments").document(commentId).getDocument()
        guard let commentData = doc.data(),
              let commentUserId = commentData["userId"] as? String,
              commentUserId == userId else {
            throw CommentError.unauthorized
        }
        
        // Delete all replies first
        let repliesSnapshot = try await db.collection("comments")
            .whereField("parentCommentId", isEqualTo: commentId)
            .getDocuments()
        
        for replyDoc in repliesSnapshot.documents {
            try await replyDoc.reference.delete()
        }
        
        // Delete the comment
        try await db.collection("comments").document(commentId).delete()
        
        // Decrement banter's comment count
        try await db.collection("banterMoments").document(banterId).updateData([
            "commentCount": FieldValue.increment(Int64(-1))
        ])
        
        // Remove from local cache
        if var banterComments = comments[banterId] {
            banterComments.removeAll { $0.id == commentId }
            comments[banterId] = banterComments
        }
        
        print("✅ Comment deleted: \(commentId)")
    }
    
    // MARK: - Helper Methods
    
    /// Update comment count on banter document
    private func updateBanterCommentCount(banterId: String) async throws {
        // Use FieldValue.increment instead of direct update to avoid permission issues
        try await db.collection("banterMoments").document(banterId).updateData([
            "commentCount": FieldValue.increment(Int64(1))
        ])
        
        print("✅ Incremented comment count for banter \(banterId)")
    }
    
    /// Increment reply count on parent comment
    private func incrementParentReplyCount(commentId: String) async throws {
        try await db.collection("comments").document(commentId).updateData([
            "replyCount": FieldValue.increment(Int64(1))
        ])
    }
    
    /// Get comments from local cache
    func getComments(for banterId: String) -> [Comment] {
        return comments[banterId] ?? []
    }
    
    /// Get replies from local cache
    func getReplies(for parentCommentId: String) -> [Comment] {
        return replyThreads[parentCommentId] ?? []
    }
    
    /// Clear all cached data
    func clearCache() {
        comments.removeAll()
        replyThreads.removeAll()
    }
    
    /// Stop all listeners
    func stopListening() {
        commentListeners.forEach { $0.remove() }
        commentListeners.removeAll()
    }
}

// MARK: - Errors

enum CommentError: LocalizedError {
    case notAuthenticated
    case unauthorized
    case commentNotFound
    case postingFailed
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be signed in to comment"
        case .unauthorized:
            return "You don't have permission to edit this comment"
        case .commentNotFound:
            return "Comment not found"
        case .postingFailed:
            return "Failed to post comment"
        }
    }
}

