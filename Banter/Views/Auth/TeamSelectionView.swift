//
//  TeamSelectionView.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

struct TeamSelectionView: View {
    @Binding var selectedTeam: PremierLeagueTeam?
    @Environment(\.dismiss) var dismiss
    @State private var searchText = ""
    
    var filteredTeams: [PremierLeagueTeam] {
        if searchText.isEmpty {
            return PremierLeagueTeams.allTeams
        }
        return PremierLeagueTeams.allTeams.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            $0.shortName.localizedCaseInsensitiveContains(searchText)
        }
    }
    
    var body: some View {
        NavigationView {
            List(filteredTeams) { team in
                Button {
                    selectedTeam = team
                    dismiss()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(team.name)
                                .font(.body)
                                .fontWeight(.semibold)
                                .foregroundColor(.primary)
                            
                            Text(team.shortName)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Spacer()
                        
                        if selectedTeam?.id == team.id {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                                .font(.title3)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .searchable(text: $searchText, prompt: "Search teams...")
            .navigationTitle("Select Your Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}

#Preview {
    TeamSelectionView(selectedTeam: .constant(nil))
}

