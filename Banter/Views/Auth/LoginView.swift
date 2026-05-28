//
//  LoginView.swift
//  Banter
//
//  Simple login screen - routes to onboarding for new users
//

import SwiftUI

struct LoginView: View {
    @Binding var isAuthenticated: Bool
    @State private var showingOnboarding = false
    
    var body: some View {
        // Just show onboarding - it handles both sign in and sign up
        SimpleOnboardingView(isPresented: $showingOnboarding)
            .onAppear {
                showingOnboarding = true
            }
            .onChange(of: showingOnboarding) { _, newValue in
                if !newValue {
                    // Onboarding dismissed = user authenticated
                    if FirebaseManager.shared.isAuthenticated() {
                        isAuthenticated = true
                    }
                }
            }
    }
}

#Preview {
    LoginView(isAuthenticated: .constant(false))
}

