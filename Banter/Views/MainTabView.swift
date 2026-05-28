//
//  MainTabView.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI

struct MainTabView: View {
    @StateObject private var viewModel = FixturesViewModel()
    @StateObject private var deepLinkManager = DeepLinkManager.shared
    @State private var showTeamPicker = false
    @State private var showOnboarding = false
    @State private var profileRefreshTrigger = UUID()
    @State private var isInitializing = true
    @State private var initializationError: String?
    @State private var selectedTab = 0
    
    var body: some View {
        Group {
            if isInitializing {
                // Show loading screen during initialization
                VStack(spacing: 20) {
                    ProgressView()
                        .scaleEffect(1.5)
                    Text("Loading FootyBanter...")
                        .font(.headline)
                        .foregroundColor(.secondary)
                    
                    if let error = initializationError {
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.red)
                            .padding()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemBackground))
            } else {
                TabView(selection: $selectedTab) {
                    GamesTab(viewModel: viewModel)
                        .tabItem {
                            Label("Games", systemImage: "sportscourt.fill")
                        }
                        .tag(0)
                    
                    GamesListView()
                        .tabItem {
                            Label("Banter", systemImage: "bubble.left.and.bubble.right.fill")
                        }
                        .tag(1)
                    
                    FriendListView()
                        .tabItem {
                            Label("Add Friends", systemImage: "person.badge.plus")
                        }
                        .tag(2)
                    
                    SimpleProfileTab(showOnboarding: $showOnboarding)
                        .id(profileRefreshTrigger)
                        .tabItem {
                            Label("Profile", systemImage: "gear")
                        }
                        .tag(3)

                }
                .sheet(isPresented: $showTeamPicker) {
                    teamPickerSheet
                }
                .fullScreenCover(isPresented: $showOnboarding) {
                    SimpleOnboardingView(isPresented: $showOnboarding)
                }
                .onChange(of: showOnboarding) { _, isShowing in
                    // When onboarding is dismissed, reload the selected team and profile
                    if !isShowing && UserPreferences.shared.hasCompletedOnboarding {
                        if let savedTeam = UserPreferences.shared.selectedTeam {
                            viewModel.selectTeam(savedTeam)
                            print("✅ Reloaded team after onboarding: \(savedTeam.name)")
                        }
                        // Trigger profile refresh by changing the ID
                        profileRefreshTrigger = UUID()
                        print("✅ Triggered profile refresh after onboarding")
                    }
                }
                .onChange(of: deepLinkManager.targetTab) { _, newTab in
                    // Handle deep link tab navigation
                    if let tab = newTab {
                        print("🔗 Deep link: Switching to tab \(tab)")
                        print("🔗 Deep link: targetMatchId = \(deepLinkManager.targetMatchId ?? -1)")
                        selectedTab = tab
                    }
                }
                .onAppear {
                    // Check for pending deep link on appear
                    if let tab = deepLinkManager.targetTab {
                        print("🔗 MainTabView appeared with pending deep link to tab \(tab)")
                        selectedTab = tab
                    }
                }
            }
        }
        .task {
            await initializeApp()
        }
    }
    
    // MARK: - Team Picker Sheet
    
    private var teamPickerSheet: some View {
        NavigationView {
            List(PremierLeagueTeams.allTeams) { team in
                Button {
                    UserPreferences.shared.selectedTeam = team
                    viewModel.selectTeam(team)
                    showTeamPicker = false
                } label: {
                    HStack {
                        Text(team.name)
                            .foregroundColor(.primary)
                        
                        Spacer()
                        
                        if team.id == viewModel.selectedTeam.id {
                            Image(systemName: "checkmark")
                                .foregroundColor(.green)
                        }
                    }
                }
            }
            .navigationTitle("Select Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        showTeamPicker = false
                    }
                }
            }
        }
    }
    
    // MARK: - Initialization
    
    private func initializeApp() async {
        print("🚀 Initializing app...")
        
        // User is already authenticated via ContentView/LoginView
        guard let userId = FirebaseManager.shared.getCurrentUserId() else {
            print("⚠️ No authenticated user - this shouldn't happen")
            await MainActor.run {
                isInitializing = false
            }
            return
        }
        
        print("✅ User authenticated: \(userId)")
        
        // STEP 1: Load user preferences and team
        print("📋 Step 1/3: Loading user preferences...")
        await MainActor.run {
            // API key is automatically loaded from APISecrets in the service
            viewModel.setAPIKey("")  // No-op, kept for compatibility
            
            // Load saved team
            if let savedTeam = UserPreferences.shared.selectedTeam {
                viewModel.selectTeam(savedTeam)
                print("✅ Loaded saved team: \(savedTeam.name)")
            } else {
                // Fallback to Arsenal (first in list) if no team is saved
                let defaultTeam = PremierLeagueTeams.allTeams[0]
                viewModel.selectTeam(defaultTeam)
                print("⚠️ No saved team found, defaulting to: \(defaultTeam.name)")
            }
        }
        
        // STEP 2: Check user profile in Firestore
        print("👤 Step 2/3: Checking user profile...")
        await checkUserProfile()
        
        // STEP 3: Request notification permission (non-blocking)
        print("🔔 Step 3/3: Requesting notification permission...")
        Task {
            let granted = await BanterNotificationService.shared.requestPermission()
            if granted {
                print("✅ Notifications enabled for Banter Alerts")
            }
        }
        
        // Small delay to ensure everything is ready (prevent race conditions)
        try? await Task.sleep(nanoseconds: 200_000_000) // 0.2 seconds
        
        // Initialization complete!
        await MainActor.run {
            isInitializing = false
            print("✅ App initialization complete")
        }
    }
    
    // MARK: - Profile Check
    
    private func checkUserProfile() async {
        guard let userId = EnhancedFirebaseManager.shared.currentUserId else {
            return
        }
        
        do {
            let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId)
            if let profile = profile {
                await MainActor.run {
                    UserPreferences.shared.username = profile.username
                    UserPreferences.shared.hasCompletedOnboarding = true
                    
                    // Load team from profile
                    if let team = PremierLeagueTeams.allTeams.first(where: { $0.id == profile.mainTeam.id }) {
                        UserPreferences.shared.selectedTeam = team
                        viewModel.selectTeam(team)
                    }
                }
                print("✅ Loaded user profile: \(profile.username)")
            } else {
                // Profile not found but user is authenticated - they need to complete onboarding
                print("⚠️ No profile found for authenticated user - showing onboarding")
                await MainActor.run {
                    showOnboarding = true
                }
            }
        } catch {
            print("❌ Failed to check user profile: \(error)")
        }
    }
}

#Preview {
    MainTabView()
}

