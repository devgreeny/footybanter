//
//  BanterMomentStore.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import SwiftUI
import Combine

/// Manages storage and retrieval of Banter moments
class BanterMomentStore: ObservableObject {
    static let shared = BanterMomentStore()
    
    @Published var moments: [BanterMoment] = []
    @Published var friendsMoments: [BanterMoment] = []
    @Published var isLoading = false
    @Published var useFirebase = false  // Toggle for Firebase vs local storage
    
    private let momentsKey = "banterMoments"
    private let firebaseManager = FirebaseManager.shared
    private let storageManager = FirebaseStorageManager.shared
    private let friendManager = FriendManager.shared
    
    private init() {
        loadMoments()
        
        // Check if Firebase is available
        Task {
            await checkFirebaseAvailability()
        }
    }
    
    // MARK: - Firebase Availability
    
    private func checkFirebaseAvailability() async {
        useFirebase = firebaseManager.isAuthenticated()
        if useFirebase {
            print("✅ Firebase available - using cloud storage")
            await fetchMomentsFromFirebase()
        } else {
            print("📱 Firebase not available - using local storage")
        }
    }
    
    // MARK: - CRUD Operations
    
    /// Save a new moment (supports both local and Firebase)
    func saveMoment(rivalTeam: String, score: String, minute: Int, matchId: Int, frontPhoto: UIImage, backPhoto: UIImage, caption: String? = nil) {
        Task {
            await saveMomentAsync(rivalTeam: rivalTeam, score: score, minute: minute, matchId: matchId, frontPhoto: frontPhoto, backPhoto: backPhoto, caption: caption)
        }
    }
    
    /// Save moment asynchronously
    private func saveMomentAsync(rivalTeam: String, score: String, minute: Int, matchId: Int, frontPhoto: UIImage, backPhoto: UIImage, caption: String?) async {
        let momentId = UUID()
        
        if useFirebase, let userId = firebaseManager.currentUserId {
            // Firebase path
            do {
                // Upload photos to Firebase Storage
                let (frontUrl, backUrl) = try await storageManager.uploadMomentPhotos(
                    userId: userId,
                    momentId: momentId.uuidString,
                    frontPhoto: frontPhoto,
                    backPhoto: backPhoto
                )
                
                // Save metadata to Firestore
                try await firebaseManager.saveMoment(
                    momentId: momentId.uuidString,
                    userId: userId,
                    matchId: matchId,
                    minute: minute,
                    frontPhotoUrl: frontUrl,
                    backPhotoUrl: backUrl,
                    rivalTeam: rivalTeam,
                    score: score,
                    caption: caption
                )
                
                // Create moment object
                let moment = BanterMoment(
                    id: momentId,
                    timestamp: Date(),
                    rivalTeam: rivalTeam,
                    score: score,
                    minute: minute,
                    matchId: matchId,
                    frontPhotoUrl: frontUrl,
                    backPhotoUrl: backUrl,
                    userId: userId,
                    caption: caption,
                    isPublic: true
                )
                
                await MainActor.run {
                    moments.insert(moment, at: 0)
                }
                
                print("✅ Saved Banter moment to Firebase: \(rivalTeam) \(score) at \(minute)'")
                
            } catch {
                print("❌ Failed to save moment to Firebase: \(error)")
            }
            
        } else {
            // Local storage path (legacy)
            guard let frontFilename = BanterMoment.savePhoto(frontPhoto, momentId: momentId, type: "front"),
                  let backFilename = BanterMoment.savePhoto(backPhoto, momentId: momentId, type: "back") else {
                print("❌ Failed to save photos locally")
                return
            }
            
            let moment = BanterMoment(
                id: momentId,
                timestamp: Date(),
                rivalTeam: rivalTeam,
                score: score,
                minute: minute,
                matchId: matchId,
                frontPhotoPath: frontFilename,
                backPhotoPath: backFilename,
                caption: caption,
                isPublic: false
            )
            
            await MainActor.run {
                moments.insert(moment, at: 0)
                persistMoments()
            }
            
            print("✅ Saved Banter moment locally: \(rivalTeam) \(score) at \(minute)'")
        }
    }
    
    /// Delete a moment
    func deleteMoment(_ moment: BanterMoment) {
        Task {
            // Delete photos
            await moment.deletePhotos()
            
            // Delete from Firestore if using Firebase
            if useFirebase {
                try? await firebaseManager.deleteMoment(momentId: moment.id.uuidString)
            }
            
            // Remove from array
            await MainActor.run {
                moments.removeAll { $0.id == moment.id }
                if !useFirebase {
                    persistMoments()
                }
            }
            
            print("🗑️ Deleted moment: \(moment.id)")
        }
    }
    
    /// Delete all moments
    func deleteAllMoments() {
        Task {
            // Delete all photos
            for moment in moments {
                await moment.deletePhotos()
                
                if useFirebase {
                    try? await firebaseManager.deleteMoment(momentId: moment.id.uuidString)
                }
            }
            
            // Clear array
            await MainActor.run {
                moments.removeAll()
                persistMoments()
            }
            
            print("🗑️ Deleted all moments")
        }
    }
    
    // MARK: - Persistence
    
    /// Save moments to UserDefaults
    private func persistMoments() {
        if let encoded = try? JSONEncoder().encode(moments) {
            UserDefaults.standard.set(encoded, forKey: momentsKey)
        }
    }
    
    /// Load moments from UserDefaults
    private func loadMoments() {
        guard let data = UserDefaults.standard.data(forKey: momentsKey),
              let decoded = try? JSONDecoder().decode([BanterMoment].self, from: data) else {
            print("📂 No saved moments found")
            return
        }
        
        moments = decoded
        print("📂 Loaded \(moments.count) moments")
    }
    
    // MARK: - Firebase Fetching
    
    /// Fetch user's moments from Firebase
    private func fetchMomentsFromFirebase() async {
        guard let userId = firebaseManager.currentUserId else {
            print("⚠️ No user ID for Firebase fetch")
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            let momentsData = try await firebaseManager.fetchUserMoments(userId: userId)
            let fetchedMoments = momentsData.compactMap { BanterMoment(from: $0) }
            
            await MainActor.run {
                self.moments = fetchedMoments.sorted { $0.timestamp > $1.timestamp }
            }
            
            print("✅ Fetched \(fetchedMoments.count) moments from Firebase")
        } catch {
            print("❌ Failed to fetch moments from Firebase: \(error)")
        }
    }
    
    /// Fetch friends' moments for a specific match
    func fetchFriendsMomentsForMatch(matchId: Int) async {
        guard useFirebase else {
            print("⚠️ Firebase not available for friends' moments")
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            let friendIds = friendManager.getFriendIds()
            guard !friendIds.isEmpty else {
                print("📭 No friends to fetch moments from")
                return
            }
            
            let momentsData = try await firebaseManager.fetchMatchMoments(matchId: matchId, friendIds: friendIds)
            let fetchedMoments = momentsData.compactMap { BanterMoment(from: $0) }
            
            await MainActor.run {
                self.friendsMoments = fetchedMoments.sorted { $0.minute < $1.minute }
            }
            
            print("✅ Fetched \(fetchedMoments.count) friends' moments for match \(matchId)")
        } catch {
            print("❌ Failed to fetch friends' moments: \(error)")
        }
    }
    
    /// Refresh all data (user moments + friends)
    func refreshAll() async {
        if useFirebase {
            await fetchMomentsFromFirebase()
        }
    }
    
    // MARK: - Helpers
    
    /// Get moments for a specific rival team
    func moments(for rivalTeam: String) -> [BanterMoment] {
        moments.filter { $0.rivalTeam == rivalTeam }
    }
    
    /// Get moments from today
    var todaysMoments: [BanterMoment] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return moments.filter { calendar.startOfDay(for: $0.timestamp) == today }
    }
    
    /// Check if we already have a moment for this match
    func hasMoment(for matchId: Int) -> Bool {
        moments.contains { $0.matchId == matchId }
    }
    
    /// Get all moments for a specific match (user + friends)
    func getAllMomentsForMatch(matchId: Int) -> [BanterMoment] {
        let userMatchMoments = moments.filter { $0.matchId == matchId }
        let friendsMatchMoments = friendsMoments.filter { $0.matchId == matchId }
        return (userMatchMoments + friendsMatchMoments).sorted { $0.minute < $1.minute }
    }
}

