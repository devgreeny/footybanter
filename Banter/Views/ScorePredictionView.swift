//
//  ScorePredictionView.swift
//  Banter
//
//  Score prediction UI shown after capturing a pre-match banter
//

import SwiftUI

struct ScorePredictionView: View {
    let match: Match
    let onComplete: (String) -> Void
    let onCancel: () -> Void
    
    @State private var homeScore: Int = 0
    @State private var awayScore: Int = 0
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                // Simple background
                Color(.systemBackground)
                    .ignoresSafeArea()
                
                VStack(spacing: 24) {
                    Spacer()
                    
                    // Title
                    Text("Predict the Score")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    // Team score selectors
                    HStack(spacing: 24) {
                        // Home team
                        VStack(spacing: 12) {
                            Text(match.teams.home.name)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .multilineTextAlignment(.center)
                                .frame(width: 100)
                                .lineLimit(2)
                            
                            // Score picker
                            scorePickerView(score: $homeScore, color: .primary)
                        }
                        
                        // VS
                        Text("-")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundColor(.secondary)
                            .padding(.bottom, 20)
                        
                        // Away team
                        VStack(spacing: 12) {
                            Text(match.teams.away.name)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .multilineTextAlignment(.center)
                                .frame(width: 100)
                                .lineLimit(2)
                            
                            // Score picker
                            scorePickerView(score: $awayScore, color: .primary)
                        }
                    }
                    
                    
                    Spacer()
                    
                    // Confirm button
                    Button {
                        let predictionString = "\(homeScore)-\(awayScore)"
                        onComplete(predictionString)
                        dismiss()
                    } label: {
                        Text("Confirm Prediction")
                            .font(.headline)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(
                                    colors: [Color.blue, Color.purple],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(12)
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
                .padding()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onCancel()
                        dismiss()
                    }
                }
            }
        }
    }
    
    // MARK: - Score Picker
    
    private func scorePickerView(score: Binding<Int>, color: Color) -> some View {
        HStack(spacing: 8) {
            // Minus button
            Button {
                if score.wrappedValue > 0 {
                    score.wrappedValue -= 1
                }
            } label: {
                Image(systemName: "minus")
                    .font(.body)
                    .foregroundColor(score.wrappedValue > 0 ? .primary : .gray)
                    .frame(width: 28, height: 28)
                    .background(Color(.tertiarySystemBackground))
                    .cornerRadius(6)
            }
            .disabled(score.wrappedValue == 0)
            
            // Score display
            Text("\(score.wrappedValue)")
                .font(.system(size: 44, weight: .bold))
                .foregroundColor(.primary)
                .frame(width: 56)
            
            // Plus button
            Button {
                if score.wrappedValue < 9 {
                    score.wrappedValue += 1
                }
            } label: {
                Image(systemName: "plus")
                    .font(.body)
                    .foregroundColor(score.wrappedValue < 9 ? .primary : .gray)
                    .frame(width: 28, height: 28)
                    .background(Color(.tertiarySystemBackground))
                    .cornerRadius(6)
            }
            .disabled(score.wrappedValue >= 9)
        }
    }
    
    // MARK: - Helper
    
    /// Get team initials (e.g., "Arsenal" -> "ARS", "Man United" -> "MUN")
    private func teamInitials(_ teamName: String) -> String {
        let words = teamName.components(separatedBy: " ")
        if words.count >= 2 {
            // Multi-word team: take first letter of each word (up to 3)
            return words.prefix(3).map { String($0.prefix(1)) }.joined().uppercased()
        } else {
            // Single word: take first 3 letters
            return String(teamName.prefix(3)).uppercased()
        }
    }
}

#Preview {
    ScorePredictionView(
        match: Match(
            id: 1,
            referee: nil,
            timezone: "UTC",
            date: ISO8601DateFormatter().string(from: Date()),
            timestamp: Int(Date().timeIntervalSince1970),
            fixture: Fixture(
                id: 1,
                referee: nil,
                timezone: "UTC",
                date: ISO8601DateFormatter().string(from: Date()),
                timestamp: Int(Date().timeIntervalSince1970),
                status: MatchStatus(long: "Not Started", short: "NS", elapsed: nil)
            ),
            league: MatchLeague(
                id: 39,
                name: "Premier League",
                country: "England",
                logo: "",
                flag: "",
                season: 2024,
                round: "Regular Season - 1"
            ),
            teams: Teams(
                home: TeamInfo(id: 1, name: "Arsenal", logo: "", winner: nil),
                away: TeamInfo(id: 2, name: "Chelsea", logo: "", winner: nil)
            ),
            goals: Goals(home: nil, away: nil),
            score: Score(
                halftime: Goals(home: nil, away: nil),
                fulltime: Goals(home: nil, away: nil),
                extratime: Goals(home: nil, away: nil),
                penalty: Goals(home: nil, away: nil)
            )
        ),
        onComplete: { prediction in
            print("Prediction: \(prediction)")
        },
        onCancel: {
            print("Cancelled")
        }
    )
}

