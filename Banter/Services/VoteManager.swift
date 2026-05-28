//
//  VoteManager.swift
//  Banter
//
//  Manages voting (upvote/downvote) on banter moments
//

import Foundation
import Combine
import FirebaseFirestore
import FirebaseAuth

@MainActor
class VoteManager: ObservableObject {
    static let shared = VoteManager()
    
    @Published var userVotes: [String: VoteType] = [:] // banterId -> voteType
    @Published var banterVoteStats: [String: VoteStats] = [:] // banterId -> stats
    @Published var isLoading = false
    
    private let db = Firestore.firestore()
    private var voteListeners: [ListenerRegistration] = []
    
    private init() {}
    
    // MARK: - Vote Actions
    
    /// Upvote a banter
    func upvote(banterId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw VoteError.notAuthenticated
        }
        
        // Check if user already voted
        let existingVote = userVotes[banterId]
        
        if existingVote == .upvote {
            // Remove upvote (toggle off)
            try await removeVote(userId: userId, banterId: banterId)
        } else if existingVote == .downvote {
            // Change from downvote to upvote
            try await changeVote(userId: userId, banterId: banterId, to: .upvote)
        } else {
            // New upvote
            try await addVote(userId: userId, banterId: banterId, voteType: .upvote)
        }
    }
    
    /// Downvote a banter
    func downvote(banterId: String) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw VoteError.notAuthenticated
        }
        
        // Check if user already voted
        let existingVote = userVotes[banterId]
        
        if existingVote == .downvote {
            // Remove downvote (toggle off)
            try await removeVote(userId: userId, banterId: banterId)
        } else if existingVote == .upvote {
            // Change from upvote to downvote
            try await changeVote(userId: userId, banterId: banterId, to: .downvote)
        } else {
            // New downvote
            try await addVote(userId: userId, banterId: banterId, voteType: .downvote)
        }
    }
    
    // MARK: - Vote Operations
    
    private func addVote(userId: String, banterId: String, voteType: VoteType) async throws {
        let vote = Vote(userId: userId, banterId: banterId, voteType: voteType)
        let voteData = vote.toFirestoreData()
        
        // Use vote.id as document ID for easy lookup and preventing duplicates
        try await db.collection("votes").document(vote.id).setData(voteData)
        
        // Update local state optimistically
        await MainActor.run {
            userVotes[banterId] = voteType
            
            // Update stats
            if var stats = banterVoteStats[banterId] {
                if voteType == .upvote {
                    stats.upvotes += 1
                } else {
                    stats.downvotes += 1
                }
                banterVoteStats[banterId] = stats
            } else {
                banterVoteStats[banterId] = VoteStats(
                    upvotes: voteType == .upvote ? 1 : 0,
                    downvotes: voteType == .downvote ? 1 : 0
                )
            }
        }
        
        // Update vote count on banter document
        try await updateBanterVoteCount(banterId: banterId)
        
        print("✅ Vote added: \(voteType.rawValue) for banter \(banterId)")
    }
    
    private func removeVote(userId: String, banterId: String) async throws {
        let voteId = "\(userId)_\(banterId)"
        let previousVote = userVotes[banterId]
        
        try await db.collection("votes").document(voteId).delete()
        
        // Update local state optimistically
        await MainActor.run {
            userVotes.removeValue(forKey: banterId)
            
            // Update stats
            if var stats = banterVoteStats[banterId] {
                if previousVote == .upvote {
                    stats.upvotes = max(0, stats.upvotes - 1)
                } else if previousVote == .downvote {
                    stats.downvotes = max(0, stats.downvotes - 1)
                }
                banterVoteStats[banterId] = stats
            }
        }
        
        // Update vote count on banter document
        try await updateBanterVoteCount(banterId: banterId)
        
        print("✅ Vote removed for banter \(banterId)")
    }
    
    private func changeVote(userId: String, banterId: String, to newVoteType: VoteType) async throws {
        let previousVote = userVotes[banterId]
        let vote = Vote(userId: userId, banterId: banterId, voteType: newVoteType)
        let voteData = vote.toFirestoreData()
        
        // Update the vote document
        try await db.collection("votes").document(vote.id).setData(voteData)
        
        // Update local state optimistically
        await MainActor.run {
            userVotes[banterId] = newVoteType
            
            // Update stats (decrease old, increase new)
            if var stats = banterVoteStats[banterId] {
                if previousVote == .upvote {
                    stats.upvotes = max(0, stats.upvotes - 1)
                    stats.downvotes += 1
                } else if previousVote == .downvote {
                    stats.downvotes = max(0, stats.downvotes - 1)
                    stats.upvotes += 1
                }
                banterVoteStats[banterId] = stats
            }
        }
        
        // Update vote count on banter document
        try await updateBanterVoteCount(banterId: banterId)
        
        print("✅ Vote changed to \(newVoteType.rawValue) for banter \(banterId)")
    }
    
    // MARK: - Fetch Votes
    
    /// Fetch user's votes for a list of banters
    func fetchUserVotes(banterIds: [String]) async throws {
        guard let userId = Auth.auth().currentUser?.uid else {
            throw VoteError.notAuthenticated
        }
        
        guard !banterIds.isEmpty else { return }
        
        // Firestore 'in' query limit is 10, so batch them
        let batches = banterIds.chunked(into: 10)
        var allVotes: [Vote] = []
        
        for batch in batches {
            let voteIds = batch.map { "\(userId)_\($0)" }
            
            let snapshot = try await db.collection("votes")
                .whereField(FieldPath.documentID(), in: voteIds)
                .getDocuments()
            
            let votes = snapshot.documents.compactMap { doc in
                Vote(from: doc.data(), id: doc.documentID)
            }
            
            allVotes.append(contentsOf: votes)
        }
        
        // Update local state
        await MainActor.run {
            for vote in allVotes {
                userVotes[vote.banterId] = vote.voteType
            }
        }
        
        print("✅ Fetched \(allVotes.count) user votes")
    }
    
    /// Fetch vote statistics for a list of banters
    func fetchVoteStats(banterIds: [String]) async throws {
        guard !banterIds.isEmpty else { return }
        
        // Fetch all votes for these banters
        let batches = banterIds.chunked(into: 10)
        var allVotes: [Vote] = []
        
        for batch in batches {
            let snapshot = try await db.collection("votes")
                .whereField("banterId", in: batch)
                .getDocuments()
            
            let votes = snapshot.documents.compactMap { doc in
                Vote(from: doc.data(), id: doc.documentID)
            }
            
            allVotes.append(contentsOf: votes)
        }
        
        // Calculate stats
        var statsDict: [String: VoteStats] = [:]
        for vote in allVotes {
            if statsDict[vote.banterId] == nil {
                statsDict[vote.banterId] = VoteStats()
            }
            
            if vote.voteType == .upvote {
                statsDict[vote.banterId]!.upvotes += 1
            } else {
                statsDict[vote.banterId]!.downvotes += 1
            }
        }
        
        // Update local state
        await MainActor.run {
            for (banterId, stats) in statsDict {
                banterVoteStats[banterId] = stats
            }
            
            // Initialize empty stats for banters with no votes
            for banterId in banterIds {
                if banterVoteStats[banterId] == nil {
                    banterVoteStats[banterId] = VoteStats()
                }
            }
        }
        
        print("✅ Fetched vote stats for \(banterIds.count) banters")
    }
    
    // MARK: - Helper Methods
    
    /// Update vote counts on banter document (for easy querying/sorting)
    private func updateBanterVoteCount(banterId: String) async throws {
        // Fetch all votes for this banter
        let snapshot = try await db.collection("votes")
            .whereField("banterId", isEqualTo: banterId)
            .getDocuments()
        
        let votes = snapshot.documents.compactMap { doc in
            Vote(from: doc.data(), id: doc.documentID)
        }
        
        var upvotes = 0
        var downvotes = 0
        
        for vote in votes {
            if vote.voteType == .upvote {
                upvotes += 1
            } else {
                downvotes += 1
            }
        }
        
        let score = upvotes - downvotes
        
        // Update banter document
        try await db.collection("banterMoments").document(banterId).updateData([
            "upvotes": upvotes,
            "downvotes": downvotes,
            "voteScore": score
        ])
        
        print("✅ Updated vote counts for banter \(banterId): \(upvotes) up, \(downvotes) down")
    }
    
    /// Get vote stats for a specific banter (from local cache or fetch)
    func getVoteStats(for banterId: String) -> VoteStats {
        return banterVoteStats[banterId] ?? VoteStats()
    }
    
    /// Get user's vote for a specific banter
    func getUserVote(for banterId: String) -> VoteType? {
        return userVotes[banterId]
    }
    
    /// Clear all cached data
    func clearCache() {
        userVotes.removeAll()
        banterVoteStats.removeAll()
    }
}

// MARK: - Errors

enum VoteError: LocalizedError {
    case notAuthenticated
    case alreadyVoted
    case votingFailed
    
    var errorDescription: String? {
        switch self {
        case .notAuthenticated:
            return "You must be signed in to vote"
        case .alreadyVoted:
            return "You have already voted on this banter"
        case .votingFailed:
            return "Failed to record vote"
        }
    }
}

// Note: Array.chunked(into:) extension is defined in FirebaseManager.swift

