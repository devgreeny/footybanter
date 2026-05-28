//
//  MatchBanterCarousel.swift
//  Banter
//
//  Tinder-style horizontal swipe carousel for banter posts
//

import SwiftUI

struct MatchBanterCarousel: View {
    let moments: [BanterMoment]
    let onDelete: (BanterMoment) -> Void
    
    @State private var currentIndex: Int = 0
    
    var body: some View {
        VStack(spacing: 12) {
            // Swipeable carousel
            TabView(selection: $currentIndex) {
                ForEach(Array(moments.enumerated()), id: \.element.id) { index, moment in
                    BanterMomentCard(moment: moment, userTeamLogo: nil, username: nil)
                        .tag(index)
                        .contextMenu {
                            Button(role: .destructive) {
                                withAnimation {
                                    onDelete(moment)
                                }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 550) // Fixed height for cards
            
            // Custom page indicator with count
            HStack(spacing: 8) {
                // Page dots
                ForEach(0..<moments.count, id: \.self) { index in
                    Circle()
                        .fill(index == currentIndex ? Color.blue : Color.gray.opacity(0.3))
                        .frame(width: 8, height: 8)
                        .animation(.easeInOut(duration: 0.2), value: currentIndex)
                }
                
                Spacer()
                
                // Count indicator
                Text("\(currentIndex + 1) of \(moments.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(.systemGray6))
                    .cornerRadius(12)
            }
            .padding(.horizontal)
        }
    }
}

// MARK: - Preview

#Preview {
    MatchBanterCarousel(
        moments: [
            BanterMoment(
                rivalTeam: "Tottenham",
                score: "2-1",
                minute: 67,
                matchId: 12345,
                userId: "user1",
                username: "john_doe",
                caption: "GET IN! 🔥",
                isPublic: true
            ),
            BanterMoment(
                rivalTeam: "Tottenham",
                score: "2-1",
                minute: 67,
                matchId: 12345,
                userId: "user2",
                username: "jane_smith",
                caption: "HAHAHA 😂",
                isPublic: true
            ),
        ],
        onDelete: { _ in }
    )
    .padding()
}

