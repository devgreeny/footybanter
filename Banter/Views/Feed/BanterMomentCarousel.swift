//
//  BanterMomentCarousel.swift
//  Banter
//
//  Swipeable carousel for banters from the same moment
//

import SwiftUI

struct BanterMomentCarousel: View {
    let banters: [BanterMoment]
    let userTeamLogos: [String: String]
    let userUsernames: [String: String]
    let matchId: Int
    let matchTimestamp: Date
    let hasPostedBanters: Bool
    var homeTeamLogo: String? = nil  // For prediction badge
    var awayTeamLogo: String? = nil  // For prediction badge
    var onDelete: (() -> Void)? = nil
    @State private var currentIndex = 0
    
    private var currentUserId: String? {
        FirebaseManager.shared.currentUserId
    }
    
    private var userHasPosted: Bool {
        guard let userId = currentUserId else { return false }
        return banters.contains { $0.userId == userId }
    }
    
    var body: some View {
        if banters.isEmpty {
            // Empty pre-match moment - show placeholder
            EmptyPreMatchCard(matchId: matchId, matchTimestamp: matchTimestamp)
        } else {
            VStack(spacing: 12) {
                // Show banters in carousel
                if banters.count == 1 {
                    // Single banter - no carousel needed
                    BanterMomentCard(
                        moment: banters[0], 
                        userTeamLogo: userTeamLogos[banters[0].userId ?? ""],
                        username: getUsernameForBanter(banters[0]),
                        homeTeamLogo: homeTeamLogo,
                        awayTeamLogo: awayTeamLogo,
                        onDelete: onDelete
                    )
                } else {
                    // Multiple banters - show carousel
                    TabView(selection: $currentIndex) {
                        ForEach(Array(banters.enumerated()), id: \.element.id) { index, banter in
                            BanterMomentCard(
                                moment: banter, 
                                userTeamLogo: userTeamLogos[banter.userId ?? ""],
                                username: getUsernameForBanter(banter),
                                homeTeamLogo: homeTeamLogo,
                                awayTeamLogo: awayTeamLogo,
                                onDelete: onDelete
                            )
                            .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                    .frame(height: 620) // Approximate card height
                    .indexViewStyle(.page(backgroundDisplayMode: .always))
                }
                
                // Show "Add Your Banter" button if user hasn't posted yet
                if !userHasPosted {
                    AddYourBanterButton(moment: banters[0])
                        .padding(.horizontal)
                }
            }
        }
    }
    
    private func getUsernameForBanter(_ banter: BanterMoment) -> String? {
        // First try the username from the banter itself
        if let username = banter.username {
            return username
        }
        // Fall back to cached username from profile
        if let userId = banter.userId {
            return userUsernames[userId]
        }
        return nil
    }
}

struct AddYourBanterButton: View {
    let moment: BanterMoment
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        Button {
            NotificationCenter.default.post(
                name: NSNotification.Name("OpenCameraForMatch"),
                object: nil,
                userInfo: ["matchId": moment.matchId]
            )
        } label: {
            HStack {
                Image(systemName: "camera.fill")
                    .font(.title3)
                Text("Add Your Banter")
                    .font(.headline)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                LinearGradient(
                    colors: [Color.blue, Color.blue.opacity(0.8)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .cornerRadius(12)
            .shadow(color: .blue.opacity(0.3), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }
}

struct EmptyPreMatchCard: View {
    let matchId: Int
    let matchTimestamp: Date
    
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "camera.fill")
                .font(.system(size: 60))
                .foregroundColor(.blue)
            
            Text("Be the first to banter!")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Post a pre-match prediction and trash talk your friends")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            
            Button {
                NotificationCenter.default.post(
                    name: NSNotification.Name("OpenCameraForMatch"),
                    object: nil,
                    userInfo: ["matchId": matchId]
                )
            } label: {
                HStack {
                    Image(systemName: "camera")
                    Text("Post Banter")
                }
                .font(.headline)
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(Color.blue)
                .cornerRadius(12)
            }
            
            Spacer()
        }
        .frame(height: 400)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
    }
}

#Preview {
    BanterMomentCarousel(
        banters: [
            BanterMoment(
                rivalTeam: "Chelsea",
                score: "2-1",
                minute: 45,
                matchId: 123,
                upvotes: 42,
                downvotes: 5,
                voteScore: 37
            )
        ],
        userTeamLogos: [:],
        userUsernames: [:],
        matchId: 123,
        matchTimestamp: Date(),
        hasPostedBanters: true
    )
}

