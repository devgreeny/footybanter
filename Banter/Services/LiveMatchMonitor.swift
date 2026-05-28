//
//  LiveMatchMonitor.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import Combine
import FirebaseFirestore
import UserNotifications

@MainActor
class LiveMatchMonitor: ObservableObject {
    static let shared = LiveMatchMonitor()
    
    @Published var isMonitoring = false
    @Published var liveMatches: [Match] = []
    @Published var lastUpdateTime: Date?
    @Published var refreshCounter: Int = 0 // Increments on each update to force UI updates
    
    private var listener: ListenerRegistration?
    private var eventListeners: [ListenerRegistration] = [] // Event listeners for live matches
    // Note: Local notifications removed - all notifications now handled by Cloud Functions via FCM
    
    private let db = Firestore.firestore()
    private let firebaseMatchService = FirebaseMatchService.shared
    private let rivalManager = RivalManager.shared
    private let notificationService = BanterNotificationService.shared
    
    private init() {}
    
    // MARK: - Monitoring Control
    
    func startMonitoring() {
        guard !isMonitoring else { return }
        
        isMonitoring = true
        
        // Start real-time listener
        listener = firebaseMatchService.listenToLiveMatches { [weak self] matches in
            Task { @MainActor in
                guard let self = self else { return }
                
                self.liveMatches = matches
                self.lastUpdateTime = Date()
                self.refreshCounter += 1
                
                // Note: Notifications now handled by Cloud Functions via FCM
                // No local notifications sent from iOS app
            }
        }
        
        // Start event listeners for relevant teams
        startEventListeners()
    }
    
    func stopMonitoring() {
        guard isMonitoring else { return }
        
        isMonitoring = false
        listener?.remove()
        listener = nil
        
        // Stop all event listeners
        eventListeners.forEach { $0.remove() }
        eventListeners.removeAll()
    }
    
    // MARK: - Manual Refresh (for backward compatibility)
    
    func checkLiveMatches() async {
        print("🔄 Manually checking for live Premier League matches...")
        
        do {
            // Fetch live matches from Firestore
            let matches = try await firebaseMatchService.fetchLiveMatches()
            
            // Update state
            self.liveMatches = matches
            self.lastUpdateTime = Date()
            self.refreshCounter += 1 // Force UI update
            
            print("📊 Live matches updated: \(liveMatches.count) matches (refresh #\(refreshCounter))")
            
            // Note: Rival losing notifications now handled by Cloud Functions
            // No local notifications sent from iOS app
            
        } catch {
            print("❌ Error fetching live matches: \(error.localizedDescription)")
        }
    }
    
    // MARK: - Event Detection
    
    /// Start listening for match events for relevant matches
    func startEventListeners() {
        guard let userTeam = UserPreferences.shared.selectedTeam else {
            return
        }
        
        let userTeamName = userTeam.name
        let customRivals = UserPreferences.shared.customRivals
        
        // Get all rival team names
        let autoRivals = rivalManager.getRivals(for: userTeamName)
        let allRivals = Set(autoRivals + customRivals)
        
        // Get all relevant team IDs (user + rivals)
        let relevantTeamIds = PremierLeagueTeams.allTeams
            .filter { team in
                team.name == userTeamName || allRivals.contains(team.name)
            }
            .map { $0.id }
        
        // Listen for events involving these teams
        for teamId in relevantTeamIds {
            listenForTeamEvents(teamId: teamId)
        }
    }
    
    /// Listen for events involving a specific team
    private func listenForTeamEvents(teamId: Int) {
        // Listen for home matches
        let homeListener = db.collection("matchEvents")
            .whereField("teamId", isEqualTo: teamId)
            .addSnapshotListener { [weak self] (snapshot: QuerySnapshot?, error: Error?) in
                Task { @MainActor in
                    guard self != nil else { return }
                    
                    if let error = error {
                        print("❌ Event listener error (team \(teamId)): \(error.localizedDescription)")
                        return
                    }
                    
                    guard let documents = snapshot?.documentChanges else { 
                        return 
                    }
                    
                    // Process new events (notifications sent by Cloud Functions)
                    for change in documents {
                        if change.type == DocumentChangeType.added {
                            _ = MatchEvent(from: change.document.data())
                        }
                    }
                }
            }
        
        eventListeners.append(homeListener)
    }
    
    // Local notification methods removed
    // All notifications now handled by Cloud Functions via FCM
    
    // MARK: - Manual Refresh
    
    func refresh() async {
        await checkLiveMatches()
    }
    
    // MARK: - Cleanup
    // (No cleanup needed - notifications handled by Cloud Functions)
}

