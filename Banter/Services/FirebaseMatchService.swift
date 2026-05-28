//
//  FirebaseMatchService.swift
//  Banter
//
//  Centralized match data service that reads from Firestore
//  instead of calling API-Football directly
//

import Foundation
import FirebaseFirestore
import Combine

class FirebaseMatchService {
    static let shared = FirebaseMatchService()
    
    private let db = Firestore.firestore()
    private let premierLeagueId = 39
    private let currentSeason = 2025
    
    private init() {}
    
    // MARK: - Fetch All Fixtures
    
    /// Fetch all Premier League fixtures from Firestore
    func fetchAllFixtures() async throws -> [Match] {
        let snapshot = try await db.collection("matches")
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let matches = snapshot.documents.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        return matches
    }
    
    // MARK: - Fetch Upcoming Fixtures
    
    /// Fetch upcoming fixtures within the next X days
    func fetchUpcomingFixtures(days: Int = 14) async throws -> [Match] {
        
        let now = Date()
        let futureDate = Calendar.current.date(byAdding: .day, value: days, to: now) ?? now
        
        let nowTimestamp = Int(now.timeIntervalSince1970)
        let futureTimestamp = Int(futureDate.timeIntervalSince1970)
        
        let snapshot = try await db.collection("matches")
            .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
            .whereField("timestamp", isLessThanOrEqualTo: futureTimestamp)
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let matches = snapshot.documents.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        print("✅ Fetched \(matches.count) upcoming fixtures")
        return matches
    }
    
    // MARK: - Fetch Team Fixtures
    
    /// Fetch fixtures for a specific team
    func fetchTeamFixtures(teamId: Int, days: Int = 14) async throws -> [Match] {
        print("☁️ Fetching fixtures for team \(teamId)...")
        
        let now = Date()
        let futureDate = Calendar.current.date(byAdding: .day, value: days, to: now) ?? now
        
        let nowTimestamp = Int(now.timeIntervalSince1970)
        let futureTimestamp = Int(futureDate.timeIntervalSince1970)
        
        // Firestore requires separate queries for home and away
        async let homeMatches = db.collection("matches")
            .whereField("homeTeamId", isEqualTo: teamId)
            .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
            .whereField("timestamp", isLessThanOrEqualTo: futureTimestamp)
            .getDocuments()
        
        async let awayMatches = db.collection("matches")
            .whereField("awayTeamId", isEqualTo: teamId)
            .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
            .whereField("timestamp", isLessThanOrEqualTo: futureTimestamp)
            .getDocuments()
        
        let (homeSnapshot, awaySnapshot) = try await (homeMatches, awayMatches)
        
        let allDocs = homeSnapshot.documents + awaySnapshot.documents
        let matches = allDocs.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        // Remove duplicates and sort
        let uniqueMatches = Array(Set(matches)).sorted { $0.timestamp < $1.timestamp }
        
        print("✅ Fetched \(uniqueMatches.count) fixtures for team \(teamId)")
        return uniqueMatches
    }
    
    // MARK: - Fetch Remaining Season Fixtures
    
    /// Fetch remaining season fixtures for a specific team
    func fetchRemainingSeasonFixtures(teamId: Int) async throws -> [Match] {
        let nowTimestamp = Int(Date().timeIntervalSince1970)
        
        // Firestore requires separate queries for home and away
        async let homeMatches = db.collection("matches")
            .whereField("homeTeamId", isEqualTo: teamId)
            .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
            .getDocuments()
        
        async let awayMatches = db.collection("matches")
            .whereField("awayTeamId", isEqualTo: teamId)
            .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
            .getDocuments()
        
        let (homeSnapshot, awaySnapshot) = try await (homeMatches, awayMatches)
        
        let allDocs = homeSnapshot.documents + awaySnapshot.documents
        let matches = allDocs.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        // Remove duplicates and sort
        let uniqueMatches = Array(Set(matches)).sorted { $0.timestamp < $1.timestamp }
        
        return uniqueMatches
    }
    
    // MARK: - Fetch Live Matches
    
    /// Fetch currently live matches from the liveMatches collection
    func fetchLiveMatches() async throws -> [Match] {
        let snapshot = try await db.collection("liveMatches").getDocuments()
        
        let matches = snapshot.documents.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        return matches
    }
    
    // MARK: - Fetch Match by ID
    
    /// Fetch a specific match by its fixture ID
    func fetchMatchById(_ matchId: Int) async throws -> Match? {
        print("☁️ Fetching match with ID \(matchId)...")
        
        let snapshot = try await db.collection("matches")
            .whereField("fixtureId", isEqualTo: matchId)
            .limit(to: 1)
            .getDocuments()
        
        guard let doc = snapshot.documents.first else {
            print("⚠️ No match found with ID \(matchId)")
            return nil
        }
        
        let match = parseMatchFromDocument(doc)
        print("✅ Fetched match: \(match?.teams.home.name ?? "") vs \(match?.teams.away.name ?? "")")
        return match
    }
    
    // MARK: - Fetch Matches by Date
    
    /// Fetch all matches for a specific date
    func fetchMatchesByDate(_ date: Date) async throws -> [Match] {
        print("☁️ Fetching matches for date...")
        
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        
        let startTimestamp = Int(startOfDay.timeIntervalSince1970)
        let endTimestamp = Int(endOfDay.timeIntervalSince1970)
        
        let snapshot = try await db.collection("matches")
            .whereField("timestamp", isGreaterThanOrEqualTo: startTimestamp)
            .whereField("timestamp", isLessThan: endTimestamp)
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let matches = snapshot.documents.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        print("✅ Fetched \(matches.count) matches for date")
        return matches
    }
    
    // MARK: - Fetch Matches in Date Range
    
    /// Fetch matches within a date range (including past and future)
    func fetchMatchesInDateRange(startDate: Date, endDate: Date) async throws -> [Match] {
        
        let startTimestamp = Int(startDate.timeIntervalSince1970)
        let endTimestamp = Int(endDate.timeIntervalSince1970)
        
        let snapshot = try await db.collection("matches")
            .whereField("timestamp", isGreaterThanOrEqualTo: startTimestamp)
            .whereField("timestamp", isLessThanOrEqualTo: endTimestamp)
            .order(by: "timestamp", descending: false)
            .getDocuments()
        
        let matches = snapshot.documents.compactMap { doc -> Match? in
            return parseMatchFromDocument(doc)
        }
        
        print("✅ Fetched \(matches.count) matches in date range")
        return matches
    }
    
    /// Fetch all matches for the current season (including past matches)
    /// Only returns matches involving the specified teams
    func fetchFullSeasonMatches(teamIds: [Int]) async throws -> [Match] {
        print("☁️ Fetching full season matches for \(teamIds.count) teams (past and future)...")
        
        // Get start of season (August 1st of current year)
        let calendar = Calendar.current
        let currentYear = calendar.component(.year, from: Date())
        var startComponents = DateComponents()
        startComponents.year = currentYear
        startComponents.month = 8
        startComponents.day = 1
        
        guard let startDate = calendar.date(from: startComponents) else {
            throw NSError(domain: "FirebaseMatchService", code: -1, 
                         userInfo: [NSLocalizedDescriptionKey: "Failed to create start date"])
        }
        
        // Get end of season (July 31st of next year)
        var endComponents = DateComponents()
        endComponents.year = currentYear + 1
        endComponents.month = 7
        endComponents.day = 31
        
        guard let endDate = calendar.date(from: endComponents) else {
            throw NSError(domain: "FirebaseMatchService", code: -1,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to create end date"])
        }
        
        let startTimestamp = Int(startDate.timeIntervalSince1970)
        let endTimestamp = Int(endDate.timeIntervalSince1970)
        
        // Fetch matches for all teams in batches (Firestore 'in' limit is 10)
        let batches = teamIds.chunked(into: 10)
        var allMatches: [Match] = []
        
        for batch in batches {
            // Query for home matches
            let homeSnapshot = try await db.collection("matches")
                .whereField("homeTeamId", in: batch)
                .whereField("timestamp", isGreaterThanOrEqualTo: startTimestamp)
                .whereField("timestamp", isLessThanOrEqualTo: endTimestamp)
                .getDocuments()
            
            // Query for away matches
            let awaySnapshot = try await db.collection("matches")
                .whereField("awayTeamId", in: batch)
                .whereField("timestamp", isGreaterThanOrEqualTo: startTimestamp)
                .whereField("timestamp", isLessThanOrEqualTo: endTimestamp)
                .getDocuments()
            
            let batchMatches = (homeSnapshot.documents + awaySnapshot.documents).compactMap { doc -> Match? in
                return parseMatchFromDocument(doc)
            }
            
            allMatches.append(contentsOf: batchMatches)
        }
        
        // Remove duplicates and sort
        let uniqueMatches = Array(Set(allMatches)).sorted { $0.timestamp < $1.timestamp }
        
        print("✅ Fetched \(uniqueMatches.count) full season matches for specified teams")
        return uniqueMatches
    }
    
    /// Fetch matches from specified leagues
    func fetchMatches(forLeagues leagueNames: [String]) async throws -> [Match] {
        
        // Competitions to include
        let competitions = leagueNames
        
        // Get start of season - football seasons run August to July
        // If we're in Jan-Jul, the season started LAST year (Aug of previous year)
        // If we're in Aug-Dec, the season started THIS year (Aug of current year)
        let calendar = Calendar.current
        let currentDate = Date()
        let currentYear = calendar.component(.year, from: currentDate)
        let currentMonth = calendar.component(.month, from: currentDate)
        
        // Season start year: if Jan-Jul, use previous year; if Aug-Dec, use current year
        let seasonStartYear = currentMonth < 8 ? currentYear - 1 : currentYear
        
        var startComponents = DateComponents()
        startComponents.year = seasonStartYear
        startComponents.month = 8
        startComponents.day = 1
        
        guard let startDate = calendar.date(from: startComponents) else {
            throw NSError(domain: "FirebaseMatchService", code: -1,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to create start date"])
        }
        
        // Get end of season (July 31st of the following year)
        var endComponents = DateComponents()
        endComponents.year = seasonStartYear + 1
        endComponents.month = 7
        endComponents.day = 31
        
        guard let endDate = calendar.date(from: endComponents) else {
            throw NSError(domain: "FirebaseMatchService", code: -1,
                         userInfo: [NSLocalizedDescriptionKey: "Failed to create end date"])
        }
        
        print("📅 FirebaseMatchService: Season range: \(startDate) to \(endDate)")
        
        let startTimestamp = Int(startDate.timeIntervalSince1970)
        let endTimestamp = Int(endDate.timeIntervalSince1970)
        
        // Fetch matches for each competition
        var allMatches: [Match] = []
        
        for competition in competitions {
            let snapshot = try await db.collection("matches")
                .whereField("leagueName", isEqualTo: competition)
                .getDocuments()
            
            print("📊 FirebaseMatchService: \(competition) - found \(snapshot.documents.count) documents")
            
            let competitionMatches = snapshot.documents.compactMap { doc -> Match? in
                guard let match = parseMatchFromDocument(doc) else { 
                    print("⚠️ FirebaseMatchService: Failed to parse doc \(doc.documentID)")
                    return nil 
                }
                
                // Only include matches within the season
                if match.timestamp >= startTimestamp && match.timestamp <= endTimestamp {
                    return match
                }
                return nil
            }
            
            allMatches.append(contentsOf: competitionMatches)
        }
        
        // If no matches found, try fetching ALL matches without filter to debug
        if allMatches.isEmpty {
            print("⚠️ FirebaseMatchService: No matches found, checking collection...")
            let allDocs = try await db.collection("matches").limit(to: 5).getDocuments()
            print("📊 FirebaseMatchService: Total docs in matches collection: \(allDocs.documents.count)")
            for doc in allDocs.documents {
                let data = doc.data()
                print("   - Doc \(doc.documentID): leagueName=\(data["leagueName"] ?? "nil"), homeTeamName=\(data["homeTeamName"] ?? "nil")")
            }
        }
        
        let sortedMatches = allMatches.sorted { $0.timestamp < $1.timestamp }
        return sortedMatches
    }
    
    /// Fetch matches from default leagues (for backward compatibility)
    /// Returns matches from Premier League and Champions League
    func fetchAllPremierLeagueMatches() async throws -> [Match] {
        return try await fetchMatches(forLeagues: ["Premier League", "UEFA Champions League"])
    }
    
    /// Fetch matches from all supported leagues
    func fetchAllLeaguesMatches() async throws -> [Match] {
        let allLeagues = [
            "Premier League",
            "La Liga",
            "Serie A",
            "Bundesliga",
            "Ligue 1",
            "Championship",
            "UEFA Champions League"
        ]
        return try await fetchMatches(forLeagues: allLeagues)
    }
    
    // MARK: - Fetch Multiple Teams Fixtures
    
    /// Fetch fixtures for multiple teams (for hatewatch)
    func fetchMultipleTeamsFixtures(teamIds: [Int], days: Int = 14) async throws -> [Match] {
        let now = Date()
        let futureDate = Calendar.current.date(byAdding: .day, value: days, to: now) ?? now
        
        let nowTimestamp = Int(now.timeIntervalSince1970)
        let futureTimestamp = Int(futureDate.timeIntervalSince1970)
        
        // Firestore 'in' queries are limited to 10 items, so we batch
        let batches = teamIds.chunked(into: 10)
        var allMatches: [Match] = []
        
        for batch in batches {
            // Query for home matches
            let homeSnapshot = try await db.collection("matches")
                .whereField("homeTeamId", in: batch)
                .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
                .whereField("timestamp", isLessThanOrEqualTo: futureTimestamp)
                .getDocuments()
            
            // Query for away matches
            let awaySnapshot = try await db.collection("matches")
                .whereField("awayTeamId", in: batch)
                .whereField("timestamp", isGreaterThanOrEqualTo: nowTimestamp)
                .whereField("timestamp", isLessThanOrEqualTo: futureTimestamp)
                .getDocuments()
            
            let batchMatches = (homeSnapshot.documents + awaySnapshot.documents).compactMap { doc -> Match? in
                return parseMatchFromDocument(doc)
            }
            
            allMatches.append(contentsOf: batchMatches)
        }
        
        // Remove duplicates and sort
        let uniqueMatches = Array(Set(allMatches)).sorted { $0.timestamp < $1.timestamp }
        
        return uniqueMatches
    }
    
    // MARK: - Real-time Listeners
    
    /// Listen to live matches in real-time
    func listenToLiveMatches(onChange: @escaping ([Match]) -> Void) -> ListenerRegistration {
        
        return db.collection("liveMatches")
            .addSnapshotListener { snapshot, error in
                if let error = error {
                    print("❌ Live match listener error: \(error)")
                    return
                }
                
                guard let snapshot = snapshot else {
                    print("⚠️ No snapshot received")
                    return
                }
                
                let matches = snapshot.documents.compactMap { doc -> Match? in
                    return self.parseMatchFromDocument(doc)
                }
                
                print("🔄 Live matches updated: \(matches.count) matches")
                onChange(matches)
            }
    }
    
    // MARK: - Helper Methods
    
    /// Parse Match from Firestore document
    /// Parse match from Firestore data dictionary (public for notification handler)
    func parseMatchFromDocument(_ data: [String: Any]) -> Match? {
        return parseMatch(from: data)
    }
    
    private func parseMatchFromDocument(_ doc: DocumentSnapshot) -> Match? {
        guard let data = doc.data() else { return nil }
        return parseMatch(from: data)
    }
    
    private func parseMatch(from data: [String: Any]) -> Match? {
        
        guard let fixtureId = data["fixtureId"] as? Int,
              let timestamp = data["timestamp"] as? Int,
              let date = data["date"] as? String,
              let status = data["status"] as? String,
              let statusLong = data["statusLong"] as? String,
              let homeTeamId = data["homeTeamId"] as? Int,
              let homeTeamName = data["homeTeamName"] as? String,
              let homeTeamLogo = data["homeTeamLogo"] as? String,
              let awayTeamId = data["awayTeamId"] as? Int,
              let awayTeamName = data["awayTeamName"] as? String,
              let awayTeamLogo = data["awayTeamLogo"] as? String,
              let leagueId = data["leagueId"] as? Int,
              let leagueName = data["leagueName"] as? String,
              let season = data["season"] as? Int else {
            print("⚠️ Failed to parse required fields from match data")
            return nil
        }
        
        let elapsed = data["elapsed"] as? Int
        let homeGoals = data["homeGoals"] as? Int
        let awayGoals = data["awayGoals"] as? Int
        let round = data["round"] as? String
        
        // Construct Match object matching Match.swift structure
        return Match(
            id: fixtureId,
            referee: nil,
            timezone: "UTC",
            date: date,
            timestamp: timestamp,
            fixture: Fixture(
                id: fixtureId,
                referee: nil,
                timezone: "UTC",
                date: date,
                timestamp: timestamp,
                status: MatchStatus(
                    long: statusLong,
                    short: status,
                    elapsed: elapsed
                )
            ),
            league: MatchLeague(
                id: leagueId,
                name: leagueName,
                country: "England",
                logo: nil,
                flag: nil,
                season: season,
                round: round
            ),
            teams: Teams(
                home: TeamInfo(id: homeTeamId, name: homeTeamName, logo: homeTeamLogo, winner: nil),
                away: TeamInfo(id: awayTeamId, name: awayTeamName, logo: awayTeamLogo, winner: nil)
            ),
            goals: Goals(
                home: homeGoals,
                away: awayGoals
            ),
            score: Score(
                halftime: Goals(home: nil, away: nil),
                fulltime: Goals(home: homeGoals, away: awayGoals),
                extratime: Goals(home: nil, away: nil),
                penalty: Goals(home: nil, away: nil)
            )
        )
    }
}

