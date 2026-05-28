//
//  MomentHeaderCard.swift
//  Banter
//
//  Moment header card for the banter feed
//

import SwiftUI

struct MomentHeaderCard: View {
    let event: FeedEventInfo
    
    var body: some View {
        HStack(spacing: 12) {
            // Time badge
            Text(event.displayTime)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 48)
                .padding(.vertical, 6)
                .background(eventColor)
                .cornerRadius(8)
            
            // Event icon
            Text(event.icon)
                .font(.system(size: 28))
            
            // Event description
            VStack(alignment: .leading, spacing: 2) {
                Text(event.description)
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .lineLimit(1)
                
                Text(event.scoreString)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
        .padding(12)
        .frame(height: 60)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(eventColor.opacity(0.3), lineWidth: 2)
        )
    }
    
    // MARK: - Computed Properties
    
    private var eventColor: Color {
        switch event.eventType {
        case .goal:
            return .green
        case .card:
            if event.description.lowercased().contains("red") {
                return .red
            }
            return .yellow
        case .substitution:
            return .blue
        case .var_:
            return .purple
        case .finalWhistle:
            return .gray
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        MomentHeaderCard(event: FeedEventInfo(
            matchEventId: "1_goal_23_0",
            matchId: 1,
            minute: 23,
            eventType: .goal,
            description: "Saka scores!",
            homeScore: 1,
            awayScore: 0,
            timestamp: Date()
        ))
        
        MomentHeaderCard(event: FeedEventInfo(
            matchEventId: "1_card_45_0",
            matchId: 1,
            minute: 45,
            eventType: .card,
            description: "Fernandes Red Card",
            homeScore: 1,
            awayScore: 0,
            timestamp: Date()
        ))
        
        MomentHeaderCard(event: FeedEventInfo(
            matchEventId: "1_finalWhistle_90_0",
            matchId: 1,
            minute: 90,
            eventType: .finalWhistle,
            description: "Full Time",
            homeScore: 2,
            awayScore: 1,
            timestamp: Date()
        ))
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}

