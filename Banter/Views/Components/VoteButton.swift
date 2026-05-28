//
//  VoteButton.swift
//  Banter
//
//  Upvote/downvote button component for banter moments
//

import SwiftUI

struct VoteButtons: View {
    let banter: BanterMoment
    @StateObject private var voteManager = VoteManager.shared
    @State private var isVoting = false
    
    var userVote: VoteType? {
        voteManager.getUserVote(for: banter.id.uuidString)
    }
    
    var voteStats: VoteStats {
        voteManager.getVoteStats(for: banter.id.uuidString)
    }
    
    var body: some View {
        HStack(spacing: 20) {
            // Upvote button
            Button {
                handleUpvote()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: userVote == .upvote ? "arrow.up.circle.fill" : "arrow.up.circle")
                        .font(.title3)
                        .foregroundColor(userVote == .upvote ? .green : .primary)
                    
                    Text("\(voteStats.upvotes)")
                        .font(.subheadline)
                        .fontWeight(userVote == .upvote ? .bold : .regular)
                        .foregroundColor(userVote == .upvote ? .green : .secondary)
                }
            }
            .disabled(isVoting)
            .buttonStyle(.plain)
            
            // Downvote button
            Button {
                handleDownvote()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: userVote == .downvote ? "arrow.down.circle.fill" : "arrow.down.circle")
                        .font(.title3)
                        .foregroundColor(userVote == .downvote ? .red : .primary)
                    
                    Text("\(voteStats.downvotes)")
                        .font(.subheadline)
                        .fontWeight(userVote == .downvote ? .bold : .regular)
                        .foregroundColor(userVote == .downvote ? .red : .secondary)
                }
            }
            .disabled(isVoting)
            .buttonStyle(.plain)
        }
    }
    
    private func handleUpvote() {
        isVoting = true
        Task {
            do {
                try await voteManager.upvote(banterId: banter.id.uuidString)
                // Haptic feedback
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.impactOccurred()
            } catch {
                print("❌ Failed to upvote: \(error)")
            }
            isVoting = false
        }
    }
    
    private func handleDownvote() {
        isVoting = true
        Task {
            do {
                try await voteManager.downvote(banterId: banter.id.uuidString)
                // Haptic feedback
                let generator = UIImpactFeedbackGenerator(style: .medium)
                generator.impactOccurred()
            } catch {
                print("❌ Failed to downvote: \(error)")
            }
            isVoting = false
        }
    }
}

/// Compact version for grid items
struct CompactVoteButtons: View {
    let banter: BanterMoment
    @StateObject private var voteManager = VoteManager.shared
    
    var voteStats: VoteStats {
        voteManager.getVoteStats(for: banter.id.uuidString)
    }
    
    var body: some View {
        HStack(spacing: 8) {
            // Upvote count
            HStack(spacing: 4) {
                Image(systemName: "arrow.up")
                    .font(.caption2)
                Text("\(voteStats.upvotes)")
                    .font(.caption2)
            }
            .foregroundColor(.green)
            
            // Downvote count
            HStack(spacing: 4) {
                Image(systemName: "arrow.down")
                    .font(.caption2)
                Text("\(voteStats.downvotes)")
                    .font(.caption2)
            }
            .foregroundColor(.red)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.5))
        .cornerRadius(12)
    }
}

#Preview {
    VStack(spacing: 30) {
        VoteButtons(banter: BanterMoment(
            rivalTeam: "Chelsea",
            score: "2-1",
            minute: 45,
            matchId: 123,
            upvotes: 42,
            downvotes: 5,
            voteScore: 37
        ))
        
        CompactVoteButtons(banter: BanterMoment(
            rivalTeam: "Chelsea",
            score: "2-1",
            minute: 45,
            matchId: 123,
            upvotes: 42,
            downvotes: 5,
            voteScore: 37
        ))
    }
    .padding()
}

