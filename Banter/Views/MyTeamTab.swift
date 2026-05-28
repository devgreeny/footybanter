//
//  MyTeamTab.swift
//  Banter
//
//  Created by Noah Guarini on 10/31/25.
//

import SwiftUI

struct MyTeamTab: View {
    @ObservedObject var viewModel: FixturesViewModel
    @Binding var showTeamPicker: Bool
    
    var body: some View {
        NavigationView {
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
                } else if viewModel.remainingFixtures.isEmpty {
                    emptyStateView
                } else {
                    fixturesListView
                }
            }
            .navigationTitle("🏆 Season Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task {
                            await viewModel.fetchRemainingSeasonFixtures()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(viewModel.isLoading)
                }
            }
            .task {
                await viewModel.fetchRemainingSeasonFixtures()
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
                    await viewModel.fetchRemainingSeasonFixtures()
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
            
            Text("No Remaining Fixtures")
                .font(.title3)
                .fontWeight(.semibold)
            
            Text("No more matches scheduled for \(viewModel.selectedTeam.name) this season")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            Button {
                Task {
                    await viewModel.fetchRemainingSeasonFixtures()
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
    
    // MARK: - Helper Methods
    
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

