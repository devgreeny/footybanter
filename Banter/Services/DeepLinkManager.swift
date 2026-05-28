//
//  DeepLinkManager.swift
//  Banter
//
//  Manages deep linking from notifications to specific screens
//

import Foundation
import SwiftUI
import Combine

/// Represents different deep link destinations
enum DeepLinkDestination: Equatable {
    case none
    case gameDetail(matchId: Int)           // Open game detail view
    case gameThread(matchId: Int)           // Open game thread
    case momentDetail(matchId: Int, momentId: String)  // Open specific moment
    case camera(matchId: Int, eventId: String?, minute: Int)  // Open camera for posting
    
    static func == (lhs: DeepLinkDestination, rhs: DeepLinkDestination) -> Bool {
        switch (lhs, rhs) {
        case (.none, .none):
            return true
        case let (.gameDetail(id1), .gameDetail(id2)):
            return id1 == id2
        case let (.gameThread(id1), .gameThread(id2)):
            return id1 == id2
        case let (.momentDetail(m1, mo1), .momentDetail(m2, mo2)):
            return m1 == m2 && mo1 == mo2
        case let (.camera(m1, e1, min1), .camera(m2, e2, min2)):
            return m1 == m2 && e1 == e2 && min1 == min2
        default:
            return false
        }
    }
}

/// Manages deep linking state across the app
@MainActor
class DeepLinkManager: ObservableObject {
    static let shared = DeepLinkManager()
    
    /// The pending destination to navigate to
    @Published var pendingDestination: DeepLinkDestination = .none
    
    /// Tab to switch to (0=Games, 1=Banter, 2=Friends, 3=Profile)
    @Published var targetTab: Int? = nil
    
    /// Match ID to navigate to within the Banter tab
    @Published var targetMatchId: Int? = nil
    
    /// Whether to show the game thread
    @Published var showGameThread: Bool = false
    
    /// Moment ID to navigate to
    @Published var targetMomentId: String? = nil
    
    private init() {}
    
    /// Navigate to a game's detail view
    func navigateToGame(matchId: Int) {
        print("🔗 Deep link: Navigate to game \(matchId)")
        targetTab = 1  // Banter tab
        targetMatchId = matchId
        showGameThread = false
        pendingDestination = .gameDetail(matchId: matchId)
    }
    
    /// Navigate to a game's thread
    func navigateToGameThread(matchId: Int) {
        print("🔗 DeepLinkManager: Navigate to game thread \(matchId)")
        print("🔗 DeepLinkManager: Setting targetTab = 1, targetMatchId = \(matchId)")
        targetTab = 1  // Banter tab
        targetMatchId = matchId
        showGameThread = true
        pendingDestination = .gameThread(matchId: matchId)
        print("🔗 DeepLinkManager: Values set - targetTab: \(targetTab ?? -1), targetMatchId: \(targetMatchId ?? -1)")
    }
    
    /// Navigate to a specific moment
    func navigateToMoment(matchId: Int, momentId: String) {
        print("🔗 Deep link: Navigate to moment \(momentId) in match \(matchId)")
        targetTab = 1  // Banter tab
        targetMatchId = matchId
        targetMomentId = momentId
        pendingDestination = .momentDetail(matchId: matchId, momentId: momentId)
    }
    
    /// Clear the pending navigation after it's been handled
    func clearPendingNavigation() {
        pendingDestination = .none
        targetTab = nil
        targetMatchId = nil
        targetMomentId = nil
        showGameThread = false
    }
}

