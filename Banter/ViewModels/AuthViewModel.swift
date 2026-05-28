//
//  AuthViewModel.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import SwiftUI
import Combine

enum AuthState {
    case checking
    case needsOnboarding
    case authenticated
    case error(String)
}

@MainActor
class AuthViewModel: ObservableObject {
    @Published var authState: AuthState = .checking
    @Published var currentUser: UserProfile?
    @Published var errorMessage: String?
    
    private let cloudKitManager = CloudKitManager.shared
    
    var isAuthenticated: Bool {
        if case .authenticated = authState {
            return true
        }
        return false
    }
    
    init() {
        Task {
            await checkAuthentication()
        }
    }
    
    // MARK: - Authentication Flow
    
    func checkAuthentication() async {
        print("🔐 Checking authentication...")
        authState = .checking
        
        // Check if user is signed in to iCloud
        let isCloudKitAvailable = await cloudKitManager.checkUserAuthentication()
        
        guard isCloudKitAvailable else {
            print("❌ CloudKit not available")
            authState = .error("Please sign in to iCloud in Settings")
            return
        }
        
        // Check if user has a profile
        do {
            if let profile = try await cloudKitManager.fetchUserProfile() {
                print("✅ User authenticated: \(profile.username)")
                currentUser = profile
                authState = .authenticated
            } else {
                print("📝 New user - needs onboarding")
                authState = .needsOnboarding
            }
        } catch {
            print("❌ Auth check failed: \(error)")
            authState = .error(error.localizedDescription)
        }
    }
    
    // MARK: - Account Creation
    
    func createAccount(username: String, team: PremierLeagueTeam) async {
        print("🆕 Creating account for: \(username)")
        
        guard !username.trimmingCharacters(in: .whitespaces).isEmpty else {
            errorMessage = "Username cannot be empty"
            return
        }
        
        do {
            let profile = try await cloudKitManager.createUserProfile(
                username: username,
                team: team
            )
            
            currentUser = profile
            authState = .authenticated
            print("✅ Account created successfully")
            
        } catch {
            print("❌ Account creation failed: \(error)")
            errorMessage = "Failed to create account: \(error.localizedDescription)"
            authState = .error(error.localizedDescription)
        }
    }
    
    // MARK: - Team Management
    
    func updatePrimaryTeam(_ team: PremierLeagueTeam) async {
        do {
            try await cloudKitManager.updatePrimaryTeam(
                teamId: team.id,
                teamName: team.name
            )
            
            // Refresh user profile
            currentUser = try await cloudKitManager.fetchUserProfile()
            print("✅ Primary team updated")
            
        } catch {
            print("❌ Failed to update team: \(error)")
            errorMessage = "Failed to update team"
        }
    }
    
    func addCustomRival(_ teamName: String) async {
        guard var profile = currentUser else { return }
        
        guard !profile.customRivals.contains(teamName) else {
            errorMessage = "\(teamName) is already in your hatewatch list"
            return
        }
        
        profile.customRivals.append(teamName)
        
        do {
            try await cloudKitManager.updateCustomRivals(profile.customRivals)
            currentUser = try await cloudKitManager.fetchUserProfile()
            print("✅ Custom rival added: \(teamName)")
        } catch {
            print("❌ Failed to add rival: \(error)")
            errorMessage = "Failed to add rival"
        }
    }
    
    func removeCustomRival(_ teamName: String) async {
        guard var profile = currentUser else { return }
        
        profile.customRivals.removeAll { $0 == teamName }
        
        do {
            try await cloudKitManager.updateCustomRivals(profile.customRivals)
            currentUser = try await cloudKitManager.fetchUserProfile()
            print("✅ Custom rival removed: \(teamName)")
        } catch {
            print("❌ Failed to remove rival: \(error)")
            errorMessage = "Failed to remove rival"
        }
    }
    
    // MARK: - Logout
    
    func logout() async {
        print("👋 Logging out...")
        
        // For now, just clear local state
        // In production, you might want to clear cached data
        currentUser = nil
        authState = .needsOnboarding
        
        print("✅ Logged out")
    }
    
    func deleteAccount() async {
        print("🗑️ Deleting account...")
        
        do {
            try await cloudKitManager.deleteUserProfile()
            currentUser = nil
            authState = .needsOnboarding
            print("✅ Account deleted")
        } catch {
            print("❌ Failed to delete account: \(error)")
            errorMessage = "Failed to delete account"
        }
    }
}

