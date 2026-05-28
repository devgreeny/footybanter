//
//  OnboardingView.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    
    @State private var currentStep = 0
    @State private var username = ""
    @State private var selectedTeam: PremierLeagueTeam?
    @State private var showTeamPicker = false
    @State private var isCreatingAccount = false
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background gradient
                LinearGradient(
                    colors: [Color.blue.opacity(0.3), Color.purple.opacity(0.3)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack(spacing: 0) {
                    if currentStep == 0 {
                        welcomeStep
                    } else if currentStep == 1 {
                        usernameStep
                    } else if currentStep == 2 {
                        teamStep
                    } else if currentStep == 3 {
                        rivalsStep
                    }
                }

            }
            .sheet(isPresented: $showTeamPicker) {
                TeamSelectionView(selectedTeam: $selectedTeam)
            }
        }
    }
    
    // MARK: - Step 0: Welcome
    
    private var welcomeStep: some View {
        VStack(spacing: 32) {
            Spacer()
            
            // App Icon/Logo
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.2))
                    .frame(width: 120, height: 120)
                
                Image(systemName: "photo.stack.fill")
                    .font(.system(size: 50))
                    .foregroundColor(.white)
            }
            
            VStack(spacing: 16) {
                Text("Welcome to Banter")
                    .font(.system(size: 36, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Capture Your Banter in the Moment")
                    .font(.title3)
                    .foregroundColor(.white.opacity(0.9))
            }
            
            VStack(alignment: .leading, spacing: 16) {
                featureRow(icon: "⚽", text: "Track your team's fixtures")
                featureRow(icon: "🔥", text: "Get alerts when rivals are losing")
                featureRow(icon: "📸", text: "Capture your banter moments")
                featureRow(icon: "👥", text: "Share with your friends")
            }
            .padding(.horizontal, 40)
            
            Spacer()
            
            Button {
                withAnimation {
                    currentStep = 1
                }
            } label: {
                Text("Get Started")
                    .font(.headline)
                    .foregroundColor(.blue)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.white)
                    .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }
    
    private func featureRow(icon: String, text: String) -> some View {
        HStack(spacing: 16) {
            Text(icon)
                .font(.title2)
            
            Text(text)
                .font(.body)
                .foregroundColor(.white)
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
    
    // MARK: - Step 1: Username
    
    private var usernameStep: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 16) {
                Text("What's your name?")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                
                Text("Choose a username to get started")
                    .font(.body)
                    .foregroundColor(.white.opacity(0.8))
            }
            
            TextField("Username", text: $username)
                .textFieldStyle(.plain)
                .padding()
                .background(Color.white.opacity(0.2))
                .cornerRadius(12)
                .foregroundColor(.white)
                .font(.title3)
                .padding(.horizontal, 32)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            
            Spacer()
            
            HStack(spacing: 16) {
                Button {
                    withAnimation {
                        currentStep = 0
                    }
                } label: {
                    Text("Back")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                
                Button {
                    withAnimation {
                        currentStep = 2
                    }
                } label: {
                    Text("Next")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .disabled(username.trimmingCharacters(in: .whitespaces).isEmpty)
                .opacity(username.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1.0)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }
    
    // MARK: - Step 2: Team Selection
    
    private var teamStep: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 16) {
                Text("Pick your team")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                
                Text("We'll track their matches for you")
                    .font(.body)
                    .foregroundColor(.white.opacity(0.8))
            }
            
            Button {
                showTeamPicker = true
            } label: {
                HStack {
                    if let team = selectedTeam {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(team.name)
                                .font(.title3)
                                .fontWeight(.semibold)
                            Text(team.shortName)
                                .font(.caption)
                                .opacity(0.8)
                        }
                    } else {
                        Text("Select a team")
                            .font(.title3)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                }
                .foregroundColor(.blue)
                .padding()
                .background(Color.white)
                .cornerRadius(12)
            }
            .padding(.horizontal, 32)
            
            Spacer()
            
            HStack(spacing: 16) {
                Button {
                    withAnimation {
                        currentStep = 1
                    }
                } label: {
                    Text("Back")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white.opacity(0.2))
                        .cornerRadius(12)
                }
                
                Button {
                    withAnimation {
                        currentStep = 3
                    }
                } label: {
                    Text("Next")
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                }
                .disabled(selectedTeam == nil)
                .opacity(selectedTeam == nil ? 0.5 : 1.0)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 40)
        }
    }
    
    // MARK: - Step 3: Show Rivals
    
    private var rivalsStep: some View {
        VStack(spacing: 32) {
            Spacer()
            
            VStack(spacing: 16) {
                Text("Your Hatewatch List")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(.white)
                
                if let team = selectedTeam {
                    Text("You'll get alerts when these teams are losing")
                        .font(.body)
                        .foregroundColor(.white.opacity(0.8))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    
                    ScrollView {
                        VStack(spacing: 12) {
                            let rivals = RivalManager.shared.getRivals(for: team.name)
                            
                            ForEach(rivals, id: \.self) { rival in
                                HStack {
                                    Text(rival)
                                        .font(.body)
                                        .foregroundColor(.white)
                                    
                                    Spacer()
                                    
                                    Image(systemName: "flame.fill")
                                        .foregroundColor(.orange)
                                }
                                .padding()
                                .background(Color.white.opacity(0.2))
                                .cornerRadius(10)
                            }
                        }
                        .padding(.horizontal, 32)
                    }
                    .frame(maxHeight: 300)
                }
            }
            
            Spacer()
            
            VStack(spacing: 16) {
                if isCreatingAccount {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(1.5)
                } else {
                    Button {
                        createAccount()
                    } label: {
                        Text("Let's Go! 🔥")
                            .font(.headline)
                            .foregroundColor(.blue)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.white)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 32)
                    
                    Button {
                        withAnimation {
                            currentStep = 2
                        }
                    } label: {
                        Text("Back")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.white.opacity(0.2))
                            .cornerRadius(12)
                    }
                    .padding(.horizontal, 32)
                }
            }
            .padding(.bottom, 40)
        }
    }
    
    // MARK: - Actions
    
    private func createAccount() {
        guard let team = selectedTeam else { return }
        
        isCreatingAccount = true
        
        Task {
            await authViewModel.createAccount(username: username, team: team)
            isCreatingAccount = false
        }
    }
}

#Preview {
    OnboardingView()
        .environmentObject(AuthViewModel())
}


