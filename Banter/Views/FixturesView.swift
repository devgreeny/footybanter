//
//  FixturesView.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI

struct FixturesView: View {
    @StateObject private var viewModel = FixturesViewModel()
    @State private var apiKey: String = ""
    @State private var hasSetupAPI = false
    @State private var showTeamPicker = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                if !hasSetupAPI {
                    apiKeySetupView
                } else {
                    mainContentView
                }
            }
            .navigationTitle("⚽️ Fixtures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if hasSetupAPI {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button {
                            Task {
                                await viewModel.refresh()
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(viewModel.isLoading)
                    }
                }
            }
            .sheet(isPresented: $showTeamPicker) {
                teamPickerSheet
            }
        }
    }
    
    // MARK: - API Key Setup
    
    private var apiKeySetupView: some View {
        VStack(spacing: 20) {
            Spacer()
            
            Image(systemName: "sportscourt.fill")
                .font(.system(size: 60))
                .foregroundColor(.green)
            
            Text("Welcome to Banter")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Enter your API-Sports key to see upcoming matches")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            TextField("API Key", text: $apiKey)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 40)
                .autocapitalization(.none)
                .autocorrectionDisabled()
            
            Button {
                setupAPI()
            } label: {
                Text("Get Started")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(apiKey.isEmpty ? Color.gray : Color.green)
                    .cornerRadius(12)
            }
            .disabled(apiKey.isEmpty)
            .padding(.horizontal, 40)
            
            Link("Get Free API Key →", destination: URL(string: "https://dashboard.api-football.com/register")!)
                .font(.footnote)
                .foregroundColor(.green)
            
            Spacer()
        }
    }
    
    // MARK: - Main Content
    
    private var mainContentView: some View {
        VStack(spacing: 0) {
            // Team Selector Button
            Button {
                showTeamPicker = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your Team")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text(viewModel.selectedTeam.name)
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.down")
                        .foregroundColor(.secondary)
                }
                .padding()
                .background(Color(.systemGray6))
            }
            
            Divider()
            
            // Fixtures List
            if viewModel.isLoading {
                loadingView
            } else if let error = viewModel.errorMessage {
                errorView(message: error)
            } else if viewModel.upcomingFixtures.isEmpty {
                emptyStateView
            } else {
                fixturesListView
            }
        }
    }
    
    // MARK: - Fixtures List
    
    private var fixturesListView: some View {
        ScrollView {
            LazyVStack(spacing: 20, pinnedViews: [.sectionHeaders]) {
                ForEach(viewModel.fixturesByDate, id: \.date) { dateGroup in
                    Section {
                        VStack(spacing: 12) {
                            ForEach(dateGroup.fixtures) { match in
                                let opponent = viewModel.getOpponent(for: match)
                                FixtureCard(
                                    match: match,
                                    opponent: opponent.name,
                                    isHome: opponent.isHome
                                )
                            }
                        }
                        .padding(.horizontal)
                    } header: {
                        HStack {
                            Text(formatDate(dateGroup.date))
                                .font(.headline)
                                .fontWeight(.bold)
                            Spacer()
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                        .background(Color(.systemBackground))
                    }
                }
            }
            .padding(.vertical)
        }
    }
    
    // MARK: - Loading View
    
    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Loading fixtures...")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxHeight: .infinity)
    }
    
    // MARK: - Error View
    
    private func errorView(message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 50))
                .foregroundColor(.orange)
            
            Text("Error")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                Task {
                    await viewModel.refresh()
                }
            } label: {
                Text("Try Again")
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.green)
                    .cornerRadius(10)
            }
        }
        .frame(maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Empty State
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 50))
                .foregroundColor(.secondary)
            
            Text("No Upcoming Fixtures")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("No matches scheduled for \(viewModel.selectedTeam.name) in the next 2 weeks")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            // Debug info
            VStack(spacing: 8) {
                Text("Debug Info:")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.orange)
                
                Text("Team ID: \(viewModel.selectedTeam.id)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Text("Total fixtures fetched: \(viewModel.fixtures.count)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                
                Text("Check Xcode console for API logs")
                    .font(.caption2)
                    .foregroundColor(.orange)
                    .italic()
            }
            .padding()
            .background(Color.orange.opacity(0.1))
            .cornerRadius(8)
            .padding(.horizontal)
            
            Button {
                Task {
                    await viewModel.refresh()
                }
            } label: {
                Text("Refresh")
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
        }
        .frame(maxHeight: .infinity)
        .padding()
    }
    
    // MARK: - Team Picker Sheet
    
    private var teamPickerSheet: some View {
        NavigationView {
            List(PremierLeagueTeams.allTeams) { team in
                Button {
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
    
    // MARK: - Helper Methods
    
    private func setupAPI() {
        print("🚀 Setting up API with key: \(apiKey.prefix(10))...")
        viewModel.setAPIKey(apiKey)
        hasSetupAPI = true
        print("✅ API Setup complete, fetching fixtures...")
        Task {
            await viewModel.fetchFixtures()
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "Today"
        } else if calendar.isDateInTomorrow(date) {
            return "Tomorrow"
        } else {
            formatter.dateFormat = "EEEE, MMM d"
            return formatter.string(from: date)
        }
    }
}

#Preview {
    FixturesView()
}

