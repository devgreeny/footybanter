//
//  EventSubheader.swift
//  Banter
//
//  Subheader for specific event within a match (goal, card, etc)
//

import SwiftUI

struct EventSubheader: View {
    let event: EventBanterGroup
    
    var body: some View {
        HStack(spacing: 12) {
            // Event icon
            Image(systemName: "soccerball.circle.fill")
                .font(.title3)
                .foregroundColor(.green)
            
            // Event details
            VStack(alignment: .leading, spacing: 2) {
                Text(event.eventDescription)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                HStack(spacing: 8) {
                    Text(event.score)
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.secondary)
                    
                    Text("•")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    Text("\(event.minute)'")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            // Post count
            Text("\(event.moments.count) post\(event.moments.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(.systemGray5))
                .cornerRadius(8)
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(Color(.systemGray6).opacity(0.5))
        .cornerRadius(10)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 12) {
        EventSubheader(
            event: EventBanterGroup(
                id: "test1",
                eventDescription: "Goal by Bukayo Saka",
                score: "1-0",
                minute: 23,
                moments: []
            )
        )
        
        EventSubheader(
            event: EventBanterGroup(
                id: "test2",
                eventDescription: "Goal by Kai Havertz, Assisted by Odegaard",
                score: "2-0",
                minute: 67,
                moments: []
            )
        )
    }
    .padding()
}

