//
//  ContentView.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI
import FirebaseAuth

struct ContentView: View {
    @State private var isAuthenticated = false
    @State private var isCheckingAuth = true
    @State private var authListenerHandle: AuthStateDidChangeListenerHandle?
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    
    var body: some View {
        Group {
            if isCheckingAuth {
                // Loading state while checking auth
                VStack(spacing: 20) {
                    Image(systemName: "photo.stack.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    ProgressView()
                        .scaleEffect(1.2)
                }
            } else if isAuthenticated && hasCompletedOnboarding {
                // User is signed in AND has completed onboarding - show main app
                MainTabView()
            } else {
                // User is not signed in OR hasn't completed onboarding - show login/onboarding
                SimpleOnboardingView(isPresented: .constant(true))
            }
        }
        .onAppear {
            setupAuthListener()
        }
        .onDisappear {
            removeAuthListener()
        }
    }
    
    private func setupAuthListener() {
        // Listen for auth state changes
        authListenerHandle = FirebaseManager.shared.addAuthStateListener { userId in
            Task {
                var onboardingComplete = false
                
                if let userId = userId {
                    // Check if user has a profile (completed onboarding)
                    if let profile = try? await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId) {
                        onboardingComplete = profile != nil
                    }
                }
                
                await MainActor.run {
                    isAuthenticated = userId != nil
                    
                    // Update hasCompletedOnboarding based on profile check
                    if onboardingComplete {
                        hasCompletedOnboarding = true
                    } else if userId == nil {
                        // User signed out - reset onboarding flag
                        hasCompletedOnboarding = false
                    }
                    
                    isCheckingAuth = false
                    
                    if let userId = userId {
                        print("🔐 Auth state: Signed in as \(userId), onboarding complete: \(hasCompletedOnboarding)")
                    } else {
                        print("🔐 Auth state: Not signed in")
                    }
                }
            }
        }
    }
    
    private func removeAuthListener() {
        if let handle = authListenerHandle {
            FirebaseManager.shared.removeAuthStateListener(handle)
        }
    }
}

#Preview {
    ContentView()
}
