//
//  TestDataGenerator.swift
//  Banter
//
//  Generates test data for debugging the banter feed
//

import Foundation
import UIKit

class TestDataGenerator {
    static let shared = TestDataGenerator()
    
    private init() {}
    
    // Store mock matches for testing
    var mockMatches: [Int: Match] = [:]
    
    // Track if test mode is active
    var isTestMode: Bool = false
    
    /// Generate test banter moments with random photos
    func generateTestBanterMoments(count: Int = 5) async {
        print("🧪 Generating \(count) test banter moments...")
        
        // Create mock Match objects
        mockMatches = [:]
        let matchData: [(id: Int, homeId: Int, home: String, awayId: Int, away: String, homeGoals: Int, awayGoals: Int)] = [
            (id: 12345, homeId: 42, home: "Arsenal", awayId: 47, away: "Tottenham", homeGoals: 2, awayGoals: 1),
            (id: 12346, homeId: 40, home: "Liverpool", awayId: 50, away: "Man City", homeGoals: 3, awayGoals: 2),
            (id: 12347, homeId: 49, home: "Chelsea", awayId: 33, away: "Man United", homeGoals: 1, awayGoals: 1),
            (id: 12348, homeId: 34, home: "Newcastle", awayId: 51, away: "Brighton", homeGoals: 4, awayGoals: 0),
        ]
        
        for data in matchData {
            // Get team logos from MultiLeagueTeams
            let homeTeam = MultiLeagueTeams.allTeams().first(where: { $0.id == data.homeId })
            let awayTeam = MultiLeagueTeams.allTeams().first(where: { $0.id == data.awayId })
            
            // Get league logo
            let leagueLogo = MultiLeagueTeams.leagues.first(where: { $0.leagueId == 39 })?.leagueLogo
            
            let match = Match(
                id: data.id,
                referee: nil,
                timezone: "UTC",
                date: Date().addingTimeInterval(-7200).ISO8601Format(),
                timestamp: Int(Date().addingTimeInterval(-7200).timeIntervalSince1970),
                fixture: Fixture(
                    id: data.id,
                    referee: nil,
                    timezone: "UTC",
                    date: Date().addingTimeInterval(-7200).ISO8601Format(),
                    timestamp: Int(Date().addingTimeInterval(-7200).timeIntervalSince1970),
                    status: MatchStatus(long: "Match Finished", short: "FT", elapsed: 90)
                ),
                league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: leagueLogo, flag: nil, season: 2025, round: "Regular Season"),
                teams: Teams(
                    home: TeamInfo(id: data.homeId, name: data.home, logo: homeTeam?.logo, winner: data.homeGoals > data.awayGoals ? true : nil),
                    away: TeamInfo(id: data.awayId, name: data.away, logo: awayTeam?.logo, winner: data.awayGoals > data.homeGoals ? true : nil)
                ),
                goals: Goals(home: data.homeGoals, away: data.awayGoals),
                score: Score(
                    halftime: Goals(home: data.homeGoals - 1, away: data.awayGoals),
                    fulltime: Goals(home: data.homeGoals, away: data.awayGoals),
                    extratime: Goals(home: nil, away: nil),
                    penalty: Goals(home: nil, away: nil)
                )
            )
            mockMatches[data.id] = match
        }
        
        // Sample matches (for creating moments)
        let matches = matchData.map { (id: $0.id, home: $0.home, away: $0.away, score: "\($0.homeGoals)-\($0.awayGoals)") }
        
        // Sample users (mock friends)
        let users = [
            (id: "user1", name: "john_doe"),
            (id: "user2", name: "jane_smith"),
            (id: "user3", name: "mike_wilson"),
            (id: "user4", name: "sarah_jones"),
        ]
        
        // Define events for each match (2-3 events per match)
        let matchEvents: [Int: [(eventId: String, description: String, score: String, minute: Int)]] = [
            12345: [ // Arsenal vs Tottenham
                (eventId: "12345_goal_23", description: "Goal by Bukayo Saka", score: "1-0", minute: 23),
                (eventId: "12345_goal_67", description: "Goal by Kai Havertz, Assisted by Odegaard", score: "2-0", minute: 67),
                (eventId: "12345_goal_85", description: "Goal by Gabriel Jesus", score: "3-1", minute: 85),
            ],
            12346: [ // Liverpool vs Man City
                (eventId: "12346_goal_15", description: "Goal by Mohamed Salah", score: "1-0", minute: 15),
                (eventId: "12346_goal_34", description: "Goal by Erling Haaland", score: "1-1", minute: 34),
                (eventId: "12346_goal_78", description: "Goal by Darwin Nunez", score: "2-1", minute: 78),
            ],
            12347: [ // Chelsea vs Man United
                (eventId: "12347_goal_45", description: "Goal by Cole Palmer", score: "1-0", minute: 45),
                (eventId: "12347_goal_52", description: "Goal by Bruno Fernandes", score: "1-1", minute: 52),
            ],
            12348: [ // Newcastle vs Brighton
                (eventId: "12348_goal_12", description: "Goal by Alexander Isak", score: "1-0", minute: 12),
                (eventId: "12348_goal_28", description: "Goal by Bruno Guimaraes", score: "2-0", minute: 28),
                (eventId: "12348_goal_56", description: "Goal by Callum Wilson", score: "3-0", minute: 56),
                (eventId: "12348_goal_89", description: "Goal by Anthony Gordon", score: "4-0", minute: 89),
            ],
        ]
        
        var momentIndex = 0
        
        // Create moments for each event
        for match in matches {
            guard let events = matchEvents[match.id] else { continue }
            
            for event in events {
                // Create 2-3 moments per event
                let postsForEvent = Int.random(in: 2...3)
                
                for _ in 0..<postsForEvent {
                    guard momentIndex < count else { break }
                    
                    let user = users[momentIndex % users.count]
            
                    // Generate random images
                    let frontImage = generateRandomImage(text: "Front \(momentIndex+1)")
                    let backImage = generateRandomImage(text: "Back \(momentIndex+1)", isLandscape: true)
                    
                    // Save images to temp directory
                    let frontPath = saveImage(frontImage, filename: "test_front_\(momentIndex).jpg")
                    let backPath = saveImage(backImage, filename: "test_back_\(momentIndex).jpg")
                    
                    // Create banter moment
                    let moment = BanterMoment(
                        timestamp: Date().addingTimeInterval(TimeInterval(-momentIndex * 3600)), // Stagger timestamps
                        rivalTeam: match.away,
                        score: event.score,
                        minute: event.minute,
                        matchId: match.id,
                        matchEventId: event.eventId,
                        eventType: .goal,
                        eventDescription: event.description,
                        mediaType: .photo,
                        frontPhotoPath: frontPath,
                        backPhotoPath: backPath,
                        userId: user.id,
                        username: user.name,
                        caption: generateRandomCaption(),
                        isPublic: true
                    )
                    
                    // Add to store
                    await MainActor.run {
                        BanterMomentStore.shared.moments.append(moment)
                    }
                    
                    momentIndex += 1
                }
            }
        }
        
        // Enable test mode
        isTestMode = true
        
        print("✅ Generated \(momentIndex) test banter moments across \(matchEvents.count) matches")
    }
    
    /// Generate a random colored image with text
    private func generateRandomImage(text: String, isLandscape: Bool = false) -> UIImage {
        let size = isLandscape ? CGSize(width: 800, height: 600) : CGSize(width: 600, height: 800)
        let colors: [UIColor] = [.systemBlue, .systemGreen, .systemOrange, .systemPurple, .systemPink]
        let color = colors.randomElement() ?? .systemBlue
        
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            // Fill with random color
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            
            // Add text
            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center
            
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 48, weight: .bold),
                .foregroundColor: UIColor.white,
                .paragraphStyle: paragraphStyle
            ]
            
            let textRect = CGRect(x: 0, y: size.height / 2 - 30, width: size.width, height: 60)
            text.draw(in: textRect, withAttributes: attributes)
        }
        
        return image
    }
    
    /// Save image to temporary directory
    private func saveImage(_ image: UIImage, filename: String) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        
        let tempDir = FileManager.default.temporaryDirectory
        let fileURL = tempDir.appendingPathComponent(filename)
        
        do {
            try data.write(to: fileURL)
            return fileURL.path
        } catch {
            print("❌ Failed to save test image: \(error)")
            return nil
        }
    }
    
    /// Generate random banter caption
    private func generateRandomCaption() -> String {
        let captions = [
            "GET IN! 🔥",
            "HAHAHA 😂😂😂",
            "Where's your defense? 💀",
            "Too easy! ⚽",
            "Cry more 😭",
            "That's what I'm talking about! 🎯",
            "Boom! 💥",
            "Can't stop us! 🚀",
        ]
        return captions.randomElement() ?? "🔥"
    }
    
    /// Add mock friends to FriendManager
    func generateMockFriends() async {
        print("🧪 Generating mock friends...")
        
        let mockFriends = [
            Friend(id: "user1", username: "john_doe", selectedTeamId: 42, selectedTeamName: "Arsenal"),
            Friend(id: "user2", username: "jane_smith", selectedTeamId: 47, selectedTeamName: "Tottenham"),
            Friend(id: "user3", username: "mike_wilson", selectedTeamId: 40, selectedTeamName: "Liverpool"),
            Friend(id: "user4", username: "sarah_jones", selectedTeamId: 50, selectedTeamName: "Man City"),
        ]
        
        await MainActor.run {
            FriendManager.shared.friends = mockFriends
        }
        
        // Enable test mode
        isTestMode = true
        
        print("✅ Added \(mockFriends.count) mock friends")
    }
    
    /// Clear all test data
    func clearTestData() {
        print("🧹 Clearing test data...")
        BanterMomentStore.shared.moments.removeAll() // Just clear array, don't try to delete from Firebase
        FriendManager.shared.friends = []
        mockMatches = [:]
        isTestMode = false
        print("✅ Test data cleared")
    }
}

