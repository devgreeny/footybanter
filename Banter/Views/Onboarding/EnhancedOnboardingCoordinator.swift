//
//  EnhancedOnboardingCoordinator.swift
//  Banter
//
//  Coordinates the enhanced onboarding flow
//

import SwiftUI

enum OnboardingStep: Int, CaseIterable {
    case welcome = 0
    case username
    case mainTeam
    case likedTeams
    case hatedTeams
    case notifications
    case profilePicture // Optional
    case complete
    
    var title: String {
        switch self {
        case .welcome: return "Welcome"
        case .username: return "Username"
        case .mainTeam: return "Main Team"
        case .likedTeams: return "Liked Teams"
        case .hatedTeams: return "Rivals"
        case .notifications: return "Notifications"
        case .profilePicture: return "Profile Picture"
        case .complete: return "Complete"
        }
    }
}

struct EnhancedOnboardingCoordinator: View {
    @Binding var isPresented: Bool
    
    @State private var currentStep: OnboardingStep = .welcome
    @State private var username = ""
    @State private var isUsernameValid = false
    @State private var mainTeam: SelectedTeam?
    @State private var likedTeams: [LikedTeam] = []
    @State private var hatedTeams: [HatedTeam] = []
    @State private var notificationSettings: NotificationSettings = .default
    @State private var profileImage: UIImage?
    
    @State private var isCreatingProfile = false
    @State private var errorMessage: String?
    @State private var isAuthenticating = false
    
    private var progressStep: Int {
        switch currentStep {
        case .welcome: return 0
        case .username: return 1
        case .mainTeam: return 2
        case .likedTeams: return 3
        case .hatedTeams: return 4
        case .notifications: return 5
        case .profilePicture: return 5 // Skip this step
        case .complete: return 5
        }
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Content
                Group {
                        switch currentStep {
                        case .welcome:
                            welcomeView
                        case .username:
                            UsernameSelectionView(
                                username: $username,
                                isValid: $isUsernameValid
                            )
                        case .mainTeam:
                            MainTeamSelectionView(selectedTeam: $mainTeam)
                        case .likedTeams:
                            LikedTeamsSelectionView(
                                selectedTeams: $likedTeams,
                                mainTeam: mainTeam
                            )
                        case .hatedTeams:
                            HatedTeamsSelectionView(
                                selectedTeams: $hatedTeams,
                                mainTeam: mainTeam,
                                likedTeams: likedTeams
                            )
                        case .notifications:
                            NotificationPreferencesSimpleView(
                                settings: $notificationSettings
                            )
                        case .profilePicture:
                            profilePictureView
                        case .complete:
                            completionView
                        }
                    }
                    
                // Navigation buttons
                if currentStep != .complete {
                    navigationButtons
                }
            }
            .alert("Error", isPresented: .constant(errorMessage != nil)) {
                Button("OK") {
                    errorMessage = nil
                }
            } message: {
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                }
            }
        }
        .task {
            await authenticateUser()
        }
    }
    
    // MARK: - Welcome View
    
    private var welcomeView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 16) {
                Text("Welcome to Banter")
                    .font(.system(size: 36, weight: .bold))
                
                Text("The Real-Time Football Social App")
                    .font(.title3)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            Spacer()
        }
    }
    
    // MARK: - Profile Picture View
    
    private var profilePictureView: some View {
        VStack(spacing: 24) {
            Text("Add a Profile Picture")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("(Optional - you can add one later)")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Spacer()
            
            // Profile picture placeholder
            if let profileImage = profileImage {
                Image(uiImage: profileImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 200, height: 200)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color(.systemGray5))
                    .frame(width: 200, height: 200)
                    .overlay(
                        Image(systemName: "person.fill")
                            .font(.system(size: 80))
                            .foregroundColor(.secondary)
                    )
            }
            
            Button("Select Photo") {
                // TODO: Implement photo picker
            }
            .buttonStyle(.borderedProminent)
            
            Spacer()
        }
        .padding()
    }
    
    // MARK: - Completion View
    
    private var completionView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            if isCreatingProfile {
                ProgressView()
                    .scaleEffect(2.0)
                Text("Creating your profile...")
                    .font(.headline)
            } else {
                Text("You're all set!")
                    .font(.system(size: 36, weight: .bold))
                
                if let team = mainTeam {
                    Text("Following \(team.name)")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
        }
    }
    
    // MARK: - Navigation Buttons
    
    private var navigationButtons: some View {
        HStack(spacing: 16) {
            if currentStep != .welcome && currentStep.rawValue > 0 {
                Button("Back") {
                    goBack()
                }
                .buttonStyle(.bordered)
            }
            
            Button(nextButtonTitle) {
                goNext()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!canProceed)
        }
        .padding()
    }
    
    private var nextButtonTitle: String {
        switch currentStep {
        case .welcome:
            return "Get Started"
        case .profilePicture:
            return profileImage == nil ? "Skip" : "Finish"
        case .likedTeams, .hatedTeams:
            return "Continue"
        default:
            return "Next"
        }
    }
    
    private var canProceed: Bool {
        switch currentStep {
        case .welcome:
            return true
        case .username:
            return isUsernameValid
        case .mainTeam:
            return mainTeam != nil
        case .likedTeams, .hatedTeams, .notifications, .profilePicture:
            return true
        case .complete:
            return false
        }
    }
    
    // MARK: - Navigation Logic
    
    private func goNext() {
        // Skip profile picture step for now (not implemented)
        var nextStepRaw = currentStep.rawValue + 1
        if currentStep == .notifications {
            nextStepRaw += 1 // Skip .profilePicture, go straight to .complete
        }
        
        if let nextStep = OnboardingStep(rawValue: nextStepRaw) {
            withAnimation {
                currentStep = nextStep
            }
            
            // If reached complete, create profile
            if currentStep == .complete {
                createUserProfile()
            }
        }
    }
    
    private func goBack() {
        if let prevStep = OnboardingStep(rawValue: currentStep.rawValue - 1) {
            withAnimation {
                currentStep = prevStep
            }
        }
    }
    
    // MARK: - Profile Creation
    
    private func createUserProfile() {
        isCreatingProfile = true
        
        Task {
            do {
                // Get authenticated user
                guard let userId = FirebaseManager.shared.getCurrentUserId() else {
                    throw FirebaseError.notAuthenticated
                }
                
                // Ensure main team is selected
                guard let mainTeam = mainTeam else {
                    throw FirebaseError.invalidData
                }
                
                // Create profile
                let profile = EnhancedUserProfile(
                    id: userId,
                    username: username,
                    profilePicUrl: nil,  // Will upload later if image provided
                    mainTeam: mainTeam,
                    likedTeams: likedTeams,
                    hatedTeams: hatedTeams,
                    mainTeamLastChanged: Date(),
                    notificationSettings: notificationSettings
                )
                
                try await EnhancedFirebaseManager.shared.createUserProfile(profile)
                
                // Upload profile picture if provided
                if let profileImage = profileImage {
                    _ = try? await ProfilePictureService.shared.uploadProfilePicture(
                        userId: userId,
                        image: profileImage
                    )
                }
                
                // Mark onboarding as complete
                UserPreferences.shared.hasCompletedOnboarding = true
                
                await MainActor.run {
                    isCreatingProfile = false
                    // Delay dismissal for user to see success
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        isPresented = false
                    }
                }
            } catch {
                await MainActor.run {
                    isCreatingProfile = false
                    errorMessage = "Failed to create profile: \(error.localizedDescription)"
                }
            }
        }
    }
    
    // MARK: - Authentication
    
    private func authenticateUser() async {
        // User is already authenticated via LoginView/SimpleOnboardingView
        // This method is kept for compatibility but does nothing
        guard !isAuthenticating else { return }
        
        isAuthenticating = true
        print("🔐 User already authenticated, skipping...")
        isAuthenticating = false
    }
}

// MARK: - Preview

#Preview {
    EnhancedOnboardingCoordinator(isPresented: .constant(true))
}

