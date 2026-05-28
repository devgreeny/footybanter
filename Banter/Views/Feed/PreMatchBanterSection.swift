//
//  PreMatchBanterSection.swift
//  Banter
//
//  Pre-match banter area for upcoming matches
//

import SwiftUI

struct PreMatchBanterSection: View {
    let match: Match
    let friends: [Friend]
    let userProfile: EnhancedUserProfile?
    let onPostBanter: () -> Void // Callback to trigger camera
    
    private var relevantFriends: [Friend] {
        friends.filter { friend in
            friend.selectedTeamName == match.teams.home.name ||
            friend.selectedTeamName == match.teams.away.name
        }
    }
    
    private var timeUntilKickoff: String {
        let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
        let now = Date()
        let interval = matchDate.timeIntervalSince(now)
        
        if interval < 0 {
            return "Live Now! ⚽"
        } else if interval < 3600 {
            // Less than 1 hour
            let minutes = Int(interval / 60)
            return "Kicks off in \(minutes)m"
        } else if interval < 86400 {
            // Less than 24 hours
            let hours = Int(interval / 3600)
            return "Kicks off in \(hours)h"
        } else {
            // More than 24 hours
            let days = Int(interval / 86400)
            return "Kicks off in \(days)d"
        }
    }
    
    var body: some View {
        VStack(spacing: 16) {
            // Kickoff countdown
            HStack {
                Image(systemName: "clock.fill")
                    .foregroundColor(.blue)
                Text(timeUntilKickoff)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.blue)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(20)
            
            // Pre-match banter section
            VStack(spacing: 12) {
                Text("💬 Pre-Match Banter")
                    .font(.headline)
                
                if !relevantFriends.isEmpty {
                    // Show relevant friends
                    HStack(spacing: 12) {
                        Text("Who's watching:")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(relevantFriends) { friend in
                                    FriendBubble(friend: friend)
                                }
                            }
                        }
                    }
                } else {
                    Text("Be the first to post pre-match banter!")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                // Call to action
                Button {
                    onPostBanter()
                } label: {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text("Post Pre-Match Banter")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(12)
        }
        .padding(.horizontal)
    }
}

// MARK: - Friend Bubble Component

struct FriendBubble: View {
    let friend: Friend
    
    var body: some View {
        VStack(spacing: 4) {
            // Friend avatar placeholder
            Circle()
                .fill(Color.blue.opacity(0.2))
                .frame(width: 40, height: 40)
                .overlay(
                    Text(String(friend.username.prefix(1).uppercased()))
                        .font(.headline)
                        .foregroundColor(.blue)
                )
            
            Text(friend.username)
                .font(.caption2)
                .lineLimit(1)
                .frame(maxWidth: 50)
        }
    }
}

#Preview {
    PreMatchBanterSection(
        match: Match(
            id: 1,
            referee: nil,
            timezone: "UTC",
            date: "2025-11-25T15:00:00Z",
            timestamp: Int(Date().addingTimeInterval(7200).timeIntervalSince1970), // 2 hours from now
            fixture: Fixture(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: "2025-11-25T15:00:00Z",
                timestamp: Int(Date().addingTimeInterval(7200).timeIntervalSince1970),
                status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
            ),
            league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: nil, flag: nil, season: 2025, round: "Regular Season"),
            teams: Teams(
                home: TeamInfo(id: 42, name: "Arsenal", logo: nil, winner: nil),
                away: TeamInfo(id: 47, name: "Tottenham", logo: nil, winner: nil)
            ),
            goals: Goals(home: nil, away: nil),
            score: Score(
                halftime: Goals(home: nil, away: nil),
                fulltime: Goals(home: nil, away: nil),
                extratime: Goals(home: nil, away: nil),
                penalty: Goals(home: nil, away: nil)
            )
        ),
        friends: [
            Friend(id: "1", username: "Luke", selectedTeamId: 47, selectedTeamName: "Tottenham"),
            Friend(id: "2", username: "Sarah", selectedTeamId: 42, selectedTeamName: "Arsenal")
        ],
        userProfile: nil,
        onPostBanter: { print("🎥 Opening camera") }
    )
}

