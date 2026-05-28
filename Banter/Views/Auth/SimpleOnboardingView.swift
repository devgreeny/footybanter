//
//  SimpleOnboardingView.swift
//  Banter
//
//  Clean minimalist onboarding flow with authentication
//

import SwiftUI
import FirebaseFirestore

struct SimpleOnboardingView: View {
    @Binding var isPresented: Bool
    
    // Flow state
    @State private var currentStep = 0
    
    // Auth state
    @State private var isSignIn = false
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var authError: String?
    @State private var authSuccess: String?
    @State private var isLoading = false
    
    // Validation state
    @State private var isCheckingUsername = false
    @State private var isUsernameAvailable: Bool? = nil
    @State private var usernameCheckTask: Task<Void, Never>? = nil
    
    @State private var isCheckingEmail = false
    @State private var isEmailAvailable: Bool? = nil
    @State private var emailCheckTask: Task<Void, Never>? = nil
    
    // Team selections
    @State private var selectedTeam: SelectedTeam?
    @State private var likedTeams: [LikedTeam] = []
    @State private var hatedTeams: [HatedTeam] = []
    
    // Notification settings
    @State private var notificationSettings: NotificationSettings = .default
    
    var body: some View {
        NavigationStack {
            Group {
                switch currentStep {
                case 0:
                    authStep
                case 1:
                    favoriteTeamStep
                case 2:
                    likedTeamsStep
                case 3:
                    hatedTeamsStep
                case 4:
                    notificationsStep
                default:
                    authStep
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // Show back button, but not on auth step (step 0) or if user is already authenticated
                if currentStep > 0 && (currentStep > 1 || !FirebaseManager.shared.isAuthenticated()) {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button {
                            withAnimation {
                                currentStep -= 1
                            }
                        } label: {
                            Image(systemName: "chevron.left")
                                .foregroundColor(.primary)
                        }
                    }
                }
            }
        }
        .onAppear {
            // If user is already authenticated but needs to complete onboarding, skip auth
            if FirebaseManager.shared.isAuthenticated() && currentStep == 0 {
                Task {
                    var foundUsername = false
                    
                    // Try to get existing username from Firestore
                    if let userId = FirebaseManager.shared.getCurrentUserId(),
                       let profile = try? await FirebaseManager.shared.fetchUserProfile(userId: userId),
                       let existingUsername = profile["username"] as? String,
                       !existingUsername.isEmpty {
                        await MainActor.run {
                            username = existingUsername
                        }
                        foundUsername = true
                    }
                    
                    // Try local preferences
                    if !foundUsername {
                        if let localUsername = UserPreferences.shared.username, !localUsername.isEmpty {
                            await MainActor.run {
                                username = localUsername
                            }
                            foundUsername = true
                        }
                    }
                    
                    // Only skip to team selection if we have a username
                    await MainActor.run {
                        if foundUsername {
                            currentStep = 1
                        } else {
                            // Stay on auth step to collect username (show signup mode)
                            isSignIn = false
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Step 1: Auth
    
    private var authStep: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Logo and Header
                VStack(spacing: 12) {
                    Image("appstore")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    
                    Text("Banter")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text(isSignIn ? "Welcome back" : "Create your account")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 40)
                
                // Toggle
                Picker("", selection: $isSignIn) {
                    Text("Sign Up").tag(false)
                    Text("Sign In").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 24)
                .onChange(of: isSignIn) { _, _ in
                    authError = nil
                    authSuccess = nil
                }
                
                // Form Fields
                VStack(spacing: 16) {
                    // Username (signup only)
                    if !isSignIn {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                TextField("Username", text: $username)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .padding()
                                    .background(Color(.systemGray6))
                                    .cornerRadius(10)
                                    .onChange(of: username) { _, newValue in
                                        checkUsernameAvailability(newValue)
                                    }
                                
                                // Status indicator
                                if !username.isEmpty {
                                    if isCheckingUsername {
                                        ProgressView()
                                            .frame(width: 24)
                                    } else if let available = isUsernameAvailable {
                                        Image(systemName: available ? "checkmark.circle.fill" : "xmark.circle.fill")
                                            .foregroundColor(available ? .green : .red)
                                            .frame(width: 24)
                                    }
                                }
                            }
                            
                            // Username feedback
                            if !username.isEmpty {
                                if username.count < 3 {
                                    Text("Username must be at least 3 characters")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                } else if let available = isUsernameAvailable, !available {
                                    Text("Username is already taken")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                } else if let available = isUsernameAvailable, available {
                                    Text("Username is available")
                                        .font(.caption)
                                        .foregroundColor(.green)
                                }
                            }
                        }
                    }
                    
                    // Email
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            TextField("Email", text: $email)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .padding()
                                .background(Color(.systemGray6))
                                .cornerRadius(10)
                                .onChange(of: email) { _, newValue in
                                    if !isSignIn {
                                        checkEmailAvailability(newValue)
                                    }
                                }
                            
                            // Email status indicator (signup only)
                            if !isSignIn && !email.isEmpty && isValidEmail {
                                if isCheckingEmail {
                                    ProgressView()
                                        .frame(width: 24)
                                } else if let available = isEmailAvailable {
                                    Image(systemName: available ? "checkmark.circle.fill" : "xmark.circle.fill")
                                        .foregroundColor(available ? .green : .red)
                                        .frame(width: 24)
                                }
                            }
                        }
                        
                        // Email feedback
                        if !email.isEmpty {
                            if !isValidEmail {
                                Text("Please enter a valid email address")
                                    .font(.caption)
                                    .foregroundColor(.orange)
                            } else if !isSignIn {
                                if let available = isEmailAvailable, !available {
                                    Text("Email is already in use")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                }
                            }
                        }
                    }
                    
                    // Password
                    VStack(alignment: .leading, spacing: 6) {
                        SecureField("Password", text: $password)
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(10)
                        
                        // Password strength (signup only)
                        if !isSignIn && !password.isEmpty {
                            HStack(spacing: 4) {
                                ForEach(0..<4, id: \.self) { index in
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(index < passwordStrength.level ? passwordStrength.color : Color.gray.opacity(0.3))
                                        .frame(height: 4)
                                }
                            }
                            
                            Text(passwordStrength.text)
                                .font(.caption)
                                .foregroundColor(passwordStrength.color)
                        }
                    }
                    
                    // Confirm Password (signup only)
                    if !isSignIn {
                        VStack(alignment: .leading, spacing: 6) {
                            SecureField("Confirm Password", text: $confirmPassword)
                                .padding()
                                .background(Color(.systemGray6))
                                .cornerRadius(10)
                            
                            if !confirmPassword.isEmpty && password != confirmPassword {
                                Text("Passwords do not match")
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                        }
                    }
                    
                    // Forgot Password (sign in only)
                    if isSignIn {
                        Button {
                            forgotPassword()
                        } label: {
                            Text("Forgot Password?")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 24)
                
                // Error/Success Messages
                if let error = authError {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                        Text(error)
                    }
                    .font(.subheadline)
                    .foregroundColor(.red)
                    .padding(.horizontal, 24)
                }
                
                if let success = authSuccess {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text(success)
                    }
                    .font(.subheadline)
                    .foregroundColor(.green)
                    .padding(.horizontal, 24)
                }
                
                Spacer(minLength: 20)
                
                // Continue Button
                Button {
                    handleAuth()
                } label: {
                    if isLoading {
                        ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    } else {
                        Text(isSignIn ? "Sign In" : "Continue")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(isValidAuth ? Color.blue : Color.gray.opacity(0.3))
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                }
                .disabled(!isValidAuth || isLoading)
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }
    
    // MARK: - Password Strength
    
    private var passwordStrength: (level: Int, text: String, color: Color) {
        let length = password.count
        let hasUppercase = password.range(of: "[A-Z]", options: .regularExpression) != nil
        let hasLowercase = password.range(of: "[a-z]", options: .regularExpression) != nil
        let hasNumber = password.range(of: "[0-9]", options: .regularExpression) != nil
        let hasSpecial = password.range(of: "[^A-Za-z0-9]", options: .regularExpression) != nil
        
        var score = 0
        if length >= 6 { score += 1 }
        if length >= 8 { score += 1 }
        if hasUppercase && hasLowercase { score += 1 }
        if hasNumber { score += 1 }
        if hasSpecial { score += 1 }
        
        let level = min(score, 4)
        
        switch level {
        case 0:
            return (0, "Too short (min 6 characters)", .red)
        case 1:
            return (1, "Weak", .red)
        case 2:
            return (2, "Fair", .orange)
        case 3:
            return (3, "Good", .blue)
        default:
            return (4, "Strong", .green)
        }
    }
    
    // MARK: - Username Availability Check
    
    private func checkUsernameAvailability(_ newUsername: String) {
        // Cancel any existing check
        usernameCheckTask?.cancel()
        
        // Reset state if empty or too short
        guard newUsername.count >= 3 else {
            isUsernameAvailable = nil
            isCheckingUsername = false
            return
        }
        
        // Debounce the check
        isCheckingUsername = true
        usernameCheckTask = Task {
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
            
            guard !Task.isCancelled else { return }
            
            do {
                let available = try await EnhancedFirebaseManager.shared.isUsernameAvailable(newUsername)
                await MainActor.run {
                    guard !Task.isCancelled else { return }
                    isUsernameAvailable = available
                    isCheckingUsername = false
                }
            } catch {
                await MainActor.run {
                    isCheckingUsername = false
                }
            }
        }
    }
    
    private func checkEmailAvailability(_ newEmail: String) {
        // Cancel any existing check
        emailCheckTask?.cancel()
        
        // Reset state if not a valid email
        guard isValidEmail else {
            isEmailAvailable = nil
            isCheckingEmail = false
            return
        }
        
        // Debounce the check
        isCheckingEmail = true
        emailCheckTask = Task {
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
            
            guard !Task.isCancelled else { return }
            
            do {
                let available = try await EnhancedFirebaseManager.shared.isEmailAvailable(newEmail)
                await MainActor.run {
                    guard !Task.isCancelled else { return }
                    isEmailAvailable = available
                    isCheckingEmail = false
                }
            } catch {
                await MainActor.run {
                    isCheckingEmail = false
                }
            }
        }
    }
    
    private var isValidAuth: Bool {
        if isSignIn {
            return isValidEmail && !password.isEmpty
        } else {
            return username.count >= 3 && 
                   isUsernameAvailable == true && 
                   !isCheckingUsername &&
                   isValidEmail && 
                   isEmailAvailable == true &&
                   !isCheckingEmail &&
                   password.count >= 6 && 
                   password == confirmPassword
        }
    }
    
    private var isValidEmail: Bool {
        let emailRegex = #"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#
        return email.range(of: emailRegex, options: .regularExpression) != nil
    }
    
    private func forgotPassword() {
        authError = nil
        authSuccess = nil
        
        guard isValidEmail else {
            authError = "Please enter your email address first"
            return
        }
        
        Task {
            do {
                try await FirebaseManager.shared.sendPasswordResetEmail(email: email)
                await MainActor.run {
                    authSuccess = "Password reset email sent! Check your inbox."
                }
            } catch {
                await MainActor.run {
                    authError = "Could not send reset email. Check your email address."
                }
            }
        }
    }
    
    private func handleAuth() {
        authError = nil
        isLoading = true
        
        Task {
            do {
                if isSignIn {
                    // Sign in existing user
                    let userId = try await FirebaseManager.shared.signInWithEmail(email: email, password: password)
                    
                    // Load user preferences from Firestore
                    if let profile = try await FirebaseManager.shared.fetchUserProfile(userId: userId) {
                        await MainActor.run {
                            if let storedUsername = profile["username"] as? String {
                                UserPreferences.shared.username = storedUsername
                            }
                            if let teamId = profile["selectedTeamId"] as? Int {
                                UserPreferences.shared.selectedTeam = PremierLeagueTeams.allTeams.first { $0.id == teamId }
                            }
                            UserPreferences.shared.hasCompletedOnboarding = true
                        }
                    }
                    
                    // Save pending FCM token
                    await savePendingFCMToken(userId: userId)
                    
                    await MainActor.run {
                        isLoading = false
                        isPresented = false
                    }
                } else {
                    // Create new account
                    _ = try await FirebaseManager.shared.signUpWithEmail(email: email, password: password, username: username)
                    
                    await MainActor.run {
                        isLoading = false
                        currentStep = 1
                    }
                }
            } catch let error as AuthError {
                await MainActor.run {
                    isLoading = false
                    authError = error.errorDescription
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    authError = error.localizedDescription
                }
            }
        }
    }
    
    // MARK: - Step 2: Favorite Team
    
    private var favoriteTeamStep: some View {
        VStack(spacing: 0) {
            MainTeamSelectionView(selectedTeam: $selectedTeam)
            
            // Next Button
            Button {
                withAnimation {
                    currentStep = 2
                }
            } label: {
                Text("Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(selectedTeam != nil ? Color.blue : Color.gray.opacity(0.3))
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .disabled(selectedTeam == nil)
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - Step 3: Liked Teams
    
    private var likedTeamsStep: some View {
        VStack(spacing: 0) {
            LikedTeamsSelectionViewWithLimit(
                selectedTeams: $likedTeams,
                mainTeam: selectedTeam,
                maxTeams: 3
            )
            
            // Next Button
            Button {
                withAnimation {
                    currentStep = 3
                }
            } label: {
                Text("Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - Step 4: Hated Teams
    
    private var hatedTeamsStep: some View {
        VStack(spacing: 0) {
            HatedTeamsSelectionViewWithLimit(
                selectedTeams: $hatedTeams,
                mainTeam: selectedTeam,
                likedTeams: likedTeams,
                maxTeams: 5
            )
            
            // Next Button
            Button {
                withAnimation {
                    currentStep = 4
                }
            } label: {
                Text("Next")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 16)
        }
    }
    
    // MARK: - Step 5: Notifications
    
    private var notificationsStep: some View {
        VStack(spacing: 0) {
            NotificationPreferencesSimpleView(settings: $notificationSettings)
            
            // Finish Button
            Button {
                finishOnboarding()
            } label: {
                if isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                } else {
                    Text("Get Started")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
            }
            .disabled(isLoading)
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }
    
    private func finishOnboarding() {
        guard let mainTeam = selectedTeam,
              let userId = FirebaseManager.shared.getCurrentUserId() else {
            return
        }
        
        isLoading = true
        
        Task {
            do {
                // Get FCM token if available
                let pendingToken = UserDefaults.standard.string(forKey: "pendingFCMToken")
                print("📱 Pending FCM token: \(pendingToken ?? "none")")
                
                // Create profile WITH FCM token
                let profile = EnhancedUserProfile(
                    id: userId,
                    username: username,
                    email: email,
                    mainTeam: mainTeam,
                    likedTeams: likedTeams,
                    hatedTeams: hatedTeams,
                    notificationSettings: notificationSettings,
                    fcmToken: pendingToken
                )
                
                print("📝 Saving profile for user: \(userId), username: \(username), email: \(email), fcmToken: \(pendingToken ?? "none")")
                try await EnhancedFirebaseManager.shared.createUserProfile(profile)
                print("✅ Profile saved successfully!")
                
                // Clear pending token since it's now saved
                if pendingToken != nil {
                    UserDefaults.standard.removeObject(forKey: "pendingFCMToken")
                    print("✅ Cleared pending FCM token")
                }
                
                // Update local preferences
                await MainActor.run {
                    UserPreferences.shared.username = username
                    UserPreferences.shared.selectedTeam = PremierLeagueTeams.allTeams.first { $0.id == mainTeam.id }
                    UserPreferences.shared.hasCompletedOnboarding = true
                    
                    // Request notifications permission
                    Task {
                        _ = await BanterNotificationService.shared.requestPermission()
                    }
                    
                    isLoading = false
                    isPresented = false
                }
            } catch {
                print("❌ Failed to save profile: \(error)")
                await MainActor.run {
                    isLoading = false
                    authError = "Failed to save: \(error.localizedDescription)"
                }
            }
        }
    }
    
    private func savePendingFCMToken(userId: String) async {
        guard let pendingToken = UserDefaults.standard.string(forKey: "pendingFCMToken") else {
            return
        }
        
        do {
            try await Firestore.firestore()
                .collection("users")
                .document(userId)
                .setData(["fcmToken": pendingToken], merge: true)
            
            UserDefaults.standard.removeObject(forKey: "pendingFCMToken")
            print("✅ Saved pending FCM token for user \(userId)")
        } catch {
            print("❌ Failed to save pending FCM token: \(error)")
        }
    }
}

// MARK: - Liked Teams with Limit

struct LikedTeamsSelectionViewWithLimit: View {
    @Binding var selectedTeams: [LikedTeam]
    let mainTeam: SelectedTeam?
    let maxTeams: Int
    
    @State private var searchText = ""
    @State private var leagueTeams: [LeagueTeams] = []
    @State private var isLoading = true
    @State private var expandedLeagues: Set<Int> = []
    
    private var filteredLeagueTeams: [LeagueTeams] {
        let leagues = leagueTeams.compactMap { league -> LeagueTeams? in
            let availableTeams = league.teams.filter { team in
                team.id != mainTeam?.id
            }
            
            let filteredTeams = searchText.isEmpty ? availableTeams : availableTeams.filter { team in
                team.name.localizedCaseInsensitiveContains(searchText)
            }
            
            return filteredTeams.isEmpty ? nil : LeagueTeams(
                leagueId: league.leagueId,
                leagueName: league.leagueName,
                leagueLogo: league.leagueLogo,
                teams: filteredTeams
            )
        }
        return leagues
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Text("Teams You Like")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Select up to \(maxTeams) teams (\(selectedTeams.count)/\(maxTeams))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)
            .padding(.horizontal)
            
            if isLoading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                List {
                    if !selectedTeams.isEmpty {
                        Section {
                            Button("Clear All (\(selectedTeams.count) selected)") {
                                selectedTeams.removeAll()
                            }
                            .foregroundColor(.red)
                        }
                    }
                    
                    ForEach(filteredLeagueTeams, id: \.leagueId) { league in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedLeagues.contains(league.leagueId) || !searchText.isEmpty },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedLeagues.insert(league.leagueId)
                                    } else {
                                        expandedLeagues.remove(league.leagueId)
                                    }
                                }
                            )
                        ) {
                            ForEach(league.teams) { team in
                                Button {
                                    toggleTeamSelection(team)
                                } label: {
                                    HStack(spacing: 12) {
                                        TeamLogo(logoURL: team.logo, size: 32)
                                        
                                        Text(team.name)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        if selectedTeams.contains(where: { $0.id == team.id }) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.blue)
                                        } else if selectedTeams.count >= maxTeams {
                                            Image(systemName: "circle")
                                                .foregroundColor(.gray.opacity(0.3))
                                        } else {
                                            Image(systemName: "circle")
                                                .foregroundColor(.gray)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .disabled(selectedTeams.count >= maxTeams && !selectedTeams.contains(where: { $0.id == team.id }))
                            }
                        } label: {
                            HStack(spacing: 12) {
                                LeagueLogo(logoURL: league.leagueLogo, size: 28)
                                
                                Text(league.leagueName)
                                    .font(.headline)
                                
                                Spacer()
                                
                                Text("\(league.teams.count) teams")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search teams...")
            }
        }
        .task {
            leagueTeams = MultiLeagueTeams.leagues
            isLoading = false
        }
    }
    
    private func toggleTeamSelection(_ team: Team) {
        if let index = selectedTeams.firstIndex(where: { $0.id == team.id }) {
            selectedTeams.remove(at: index)
        } else if selectedTeams.count < maxTeams {
            selectedTeams.append(LikedTeam(id: team.id, name: team.name))
        }
    }
}

// MARK: - Hated Teams with Limit

struct HatedTeamsSelectionViewWithLimit: View {
    @Binding var selectedTeams: [HatedTeam]
    let mainTeam: SelectedTeam?
    let likedTeams: [LikedTeam]
    let maxTeams: Int
    
    @State private var searchText = ""
    @State private var leagueTeams: [LeagueTeams] = []
    @State private var smartRecommendations: [SmartRecommendation] = []
    @State private var isLoading = true
    @State private var expandedLeagues: Set<Int> = []
    
    private var filteredLeagueTeams: [LeagueTeams] {
        let likedTeamIds = likedTeams.map { $0.id }
        let smartRecIds = smartRecommendations.map { $0.id }
        
        let leagues = leagueTeams.compactMap { league -> LeagueTeams? in
            let availableTeams = league.teams.filter { team in
                team.id != mainTeam?.id &&
                !likedTeamIds.contains(team.id) &&
                !smartRecIds.contains(team.id)
            }
            
            let filteredTeams = searchText.isEmpty ? availableTeams : availableTeams.filter { team in
                team.name.localizedCaseInsensitiveContains(searchText)
            }
            
            return filteredTeams.isEmpty ? nil : LeagueTeams(
                leagueId: league.leagueId,
                leagueName: league.leagueName,
                leagueLogo: league.leagueLogo,
                teams: filteredTeams
            )
        }
        return leagues
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Text("Teams You Hate")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Select up to \(maxTeams) teams (\(selectedTeams.count)/\(maxTeams))")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)
            .padding(.horizontal)
            
            if isLoading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                List {
                    // Smart Recommendations
                    if !smartRecommendations.isEmpty {
                        Section {
                            ForEach(smartRecommendations) { smartRec in
                                Button {
                                    toggleTeamSelection(smartRec.team, isSmartRec: true)
                                } label: {
                                    HStack(spacing: 16) {
                                        TeamLogo(logoURL: smartRec.team.logo, size: 32)
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(smartRec.team.name)
                                                .foregroundColor(.primary)
                                            
                                            Text(smartRec.reason)
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        if selectedTeams.contains(where: { $0.id == smartRec.team.id }) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.blue)
                                        } else if selectedTeams.count >= maxTeams {
                                            Image(systemName: "circle")
                                                .foregroundColor(.gray.opacity(0.3))
                                        } else {
                                            Text("Add")
                                                .font(.subheadline)
                                                .foregroundColor(.blue)
                                        }
                                    }
                                }
                                .disabled(selectedTeams.count >= maxTeams && !selectedTeams.contains(where: { $0.id == smartRec.team.id }))
                            }
                        } header: {
                            Text("Suggested Rivals")
                        }
                    }
                    
                    // All Teams
                    ForEach(filteredLeagueTeams, id: \.leagueId) { league in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedLeagues.contains(league.leagueId) || !searchText.isEmpty },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedLeagues.insert(league.leagueId)
                                    } else {
                                        expandedLeagues.remove(league.leagueId)
                                    }
                                }
                            )
                        ) {
                            ForEach(league.teams) { team in
                                Button {
                                    toggleTeamSelection(team, isSmartRec: false)
                                } label: {
                                    HStack(spacing: 12) {
                                        TeamLogo(logoURL: team.logo, size: 32)
                                        
                                        Text(team.name)
                                            .foregroundColor(.primary)
                                        
                                        Spacer()
                                        
                                        if selectedTeams.contains(where: { $0.id == team.id }) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundColor(.blue)
                                        } else if selectedTeams.count >= maxTeams {
                                            Image(systemName: "circle")
                                                .foregroundColor(.gray.opacity(0.3))
                                        } else {
                                            Image(systemName: "circle")
                                                .foregroundColor(.gray)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                                .disabled(selectedTeams.count >= maxTeams && !selectedTeams.contains(where: { $0.id == team.id }))
                            }
                        } label: {
                            HStack(spacing: 12) {
                                LeagueLogo(logoURL: league.leagueLogo, size: 28)
                                
                                Text(league.leagueName)
                                    .font(.headline)
                                
                                Spacer()
                                
                                Text("\(league.teams.count) teams")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search teams...")
            }
        }
        .task {
            await loadTeamsAndRecommendations()
        }
    }
    
    private func toggleTeamSelection(_ team: Team, isSmartRec: Bool) {
        if let index = selectedTeams.firstIndex(where: { $0.id == team.id }) {
            selectedTeams.remove(at: index)
        } else if selectedTeams.count < maxTeams {
            selectedTeams.append(HatedTeam(id: team.id, name: team.name, smartRec: isSmartRec))
        }
    }
    
    private func loadTeamsAndRecommendations() async {
        leagueTeams = MultiLeagueTeams.leagues
        
        if let mainTeam = mainTeam {
            await loadSmartRecommendations(for: mainTeam)
        }
        
        isLoading = false
    }
    
    private func loadSmartRecommendations(for mainTeam: SelectedTeam) async {
        var recommendations: [(teamId: Int, reason: String)] = []
        
        guard let teamLeagueId = MultiLeagueTeams.leagueId(forTeamId: mainTeam.id),
              let teamLeagueName = MultiLeagueTeams.leagueName(forTeamId: mainTeam.id) else {
            return
        }
        
        let allTeams = MultiLeagueTeams.allTeams()
        
        // Derby rivals
        let derbyRivals = DerbyManager.getDerbyRivals(for: mainTeam.name, in: teamLeagueName)
        for rivalName in derbyRivals {
            if let team = allTeams.first(where: { $0.name == rivalName }) {
                recommendations.append((team.id, "Derby rival"))
            }
        }
        
        // Standings-based rivals
        do {
            if let standings = try await EnhancedFirebaseManager.shared.fetchLeagueStandings(leagueId: teamLeagueId) {
                let inTitleRace = standings.titleRace.contains(mainTeam.id)
                let inTopFour = standings.topFourRace.contains(mainTeam.id)
                let inRelegation = standings.relegationBattle.contains(mainTeam.id)
                
                let derbyIds = recommendations.map { $0.teamId }
                
                if inTitleRace {
                    for rivalId in standings.titleRace where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Title race competitor"))
                    }
                } else if inTopFour {
                    for rivalId in standings.topFourRace where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Top 4 race competitor"))
                    }
                } else if inRelegation {
                    for rivalId in standings.relegationBattle where rivalId != mainTeam.id && !derbyIds.contains(rivalId) {
                        recommendations.append((rivalId, "Relegation battle"))
                    }
                }
            }
        } catch {
            print("❌ Failed to fetch standings: \(error)")
        }
        
        // Filter out liked teams
        let likedTeamIds = likedTeams.map { $0.id }
        recommendations = recommendations.filter { !likedTeamIds.contains($0.teamId) }
        
        // Convert to SmartRecommendation
        smartRecommendations = recommendations.compactMap { rec in
            guard let team = allTeams.first(where: { $0.id == rec.teamId }) else { return nil }
            return SmartRecommendation(id: rec.teamId, team: team, reason: rec.reason)
        }
    }
}

// MARK: - Preview

#Preview {
    SimpleOnboardingView(isPresented: .constant(true))
}
