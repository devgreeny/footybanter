//
//  BanterGrid.swift
//  Banter
//
//  Grid view showing up to 3 banter thumbnails for a moment
//

import SwiftUI

struct BanterGrid: View {
    let banters: [BanterMoment]
    let onTap: (BanterMoment) -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Grid of banter thumbnails (max 3)
            HStack(spacing: 12) {
                ForEach(Array(banters.prefix(3).enumerated()), id: \.element.id) { index, banter in
                    BanterThumbnail(banter: banter)
                        .onTapGesture {
                            onTap(banter)
                        }
                }
            }
            .padding(.horizontal)
        }
    }
}

struct BanterThumbnail: View {
    let banter: BanterMoment
    @State private var backPhoto: UIImage?
    
    var body: some View {
        VStack(spacing: 8) {
            // Photo thumbnail
            ZStack {
                if let backPhoto = backPhoto {
                    Image(uiImage: backPhoto)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 110, height: 150)
                        .clipped()
                        .cornerRadius(12)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 110, height: 150)
                        .cornerRadius(12)
                        .overlay(
                            ProgressView()
                                .tint(.white)
                        )
                }
                
                // Username and vote overlay
                VStack {
                    Spacer()
                    
                    VStack(spacing: 4) {
                        // Vote stats
                        CompactVoteButtons(banter: banter)
                        
                        // Username
                        if let username = banter.username {
                            HStack(spacing: 4) {
                                // Show target friend if available
                                if let friendNames = banter.targetFriendNames, !friendNames.isEmpty {
                                    Image(systemName: "arrow.right")
                                        .font(.caption2)
                                        .foregroundColor(.orange)
                                    Text(friendNames.first ?? "")
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                } else {
                                    Text(username)
                                        .font(.caption2)
                                        .fontWeight(.bold)
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.7))
                            .cornerRadius(8)
                        }
                    }
                    .padding(8)
                }
            }
            .frame(width: 110, height: 150)
        }
        .task {
            backPhoto = await banter.loadBackPhoto()
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        BanterGrid(
            banters: [
                BanterMoment(
                    rivalTeam: "Chelsea",
                    score: "2-1",
                    minute: 67,
                    matchId: 123,
                    username: "James",
                    caption: "GET IN! 🔥",
                    targetFriendNames: ["Noah"]
                ),
                BanterMoment(
                    rivalTeam: "Chelsea",
                    score: "2-1",
                    minute: 67,
                    matchId: 123,
                    username: "Coster",
                    caption: "Hahaha they're done!",
                    targetFriendNames: ["James"]
                ),
                BanterMoment(
                    rivalTeam: "Chelsea",
                    score: "2-1",
                    minute: 67,
                    matchId: 123,
                    username: "Mike",
                    caption: "💀💀💀",
                    targetFriendNames: ["Noah"]
                )
            ],
            onTap: { _ in }
        )
        .padding()
    }
    .background(Color(.systemGroupedBackground))
}

