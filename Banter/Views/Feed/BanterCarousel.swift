//
//  BanterCarousel.swift
//  Banter
//
//  Horizontal swipeable carousel for multiple banters on the same moment
//

import SwiftUI

struct BanterCarousel: View {
    let banters: [BanterMoment]
    let onTap: (BanterMoment) -> Void
    
    @State private var currentIndex = 0
    
    var body: some View {
        VStack(spacing: 12) {
            // Carousel
            TabView(selection: $currentIndex) {
                ForEach(Array(banters.enumerated()), id: \.element.id) { index, banter in
                    BanterFeedCard(banter: banter)
                        .onTapGesture {
                            onTap(banter)
                        }
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 500) // Fixed height for consistent swipe experience
            
            // Page indicator dots
            if banters.count > 1 {
                HStack(spacing: 8) {
                    ForEach(0..<banters.count, id: \.self) { index in
                        Circle()
                            .fill(currentIndex == index ? Color.primary : Color.secondary.opacity(0.3))
                            .frame(width: 8, height: 8)
                            .animation(.easeInOut(duration: 0.2), value: currentIndex)
                    }
                }
                .padding(.bottom, 8)
            }
        }
    }
}

#Preview {
    BanterCarousel(
        banters: [
            BanterMoment(
                rivalTeam: "Chelsea",
                score: "2-1",
                minute: 67,
                matchId: 123,
                username: "john_doe",
                caption: "GET IN! 🔥"
            ),
            BanterMoment(
                rivalTeam: "Chelsea",
                score: "2-1",
                minute: 67,
                matchId: 123,
                username: "jane_smith",
                caption: "Hahaha they're done!"
            ),
            BanterMoment(
                rivalTeam: "Chelsea",
                score: "2-1",
                minute: 67,
                matchId: 123,
                username: "mike_jones",
                caption: "💀💀💀"
            )
        ],
        onTap: { _ in }
    )
    .padding()
}

