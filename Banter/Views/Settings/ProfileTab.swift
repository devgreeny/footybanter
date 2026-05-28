//
//  ProfileTab.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

struct ProfileTab: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    @State private var showAddRival = false
    @State private var newRivalName = ""
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    
    var body: some View {
        NavigationView {
            List {
                // User Profile Section
                Section {
                    if let user = authViewModel.currentUser {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 50))
                                    .foregroundColor(.blue)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(user.username)
                                        .font(.title3)
                                        .fontWeight(.bold)
                                    
                                    Text("Member since \(user.createdAt.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            
                            Divider()
                            
                            HStack {
                                Image(systemName: "sportscourt.fill")
                                    .foregroundColor(.green)
                                
                                Text("Primary Team:")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                                
                                Spacer()
                                
                                Text(user.primaryTeamName)
                                    .font(.body)
                                    .fontWeight(.semibold)
                            }
                        }
                        .padding(.vertical, 8)
                    }
                }
                
                // Auto Rivals Section
                if let user = authViewModel.currentUser {
                    Section(header: Text("Auto Hatewatch Teams")) {
                        let rivals = RivalManager.shared.getRivals(for: user.primaryTeamName)
                        
                        ForEach(rivals, id: \.self) { rival in
                            HStack {
                                Image(systemName: "flame.fill")
                                    .foregroundColor(.orange)
                                
                                Text(rival)
                                
                                Spacer()
                            }
                        }
                    }
                }
                
                // Custom Rivals Section
                if let user = authViewModel.currentUser {
                    Section(header: Text("Custom Hatewatch Teams")) {
                        if user.customRivals.isEmpty {
                            Text("No custom teams added")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .italic()
                        } else {
                            ForEach(user.customRivals, id: \.self) { rival in
                                HStack {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(.blue)
                                    
                                    Text(rival)
                                    
                                    Spacer()
                                    
                                    Button {
                                        removeRival(rival)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundColor(.red)
                                    }
                                }
                            }
                        }
                        
                        Button {
                            showAddRival = true
                        } label: {
                            HStack {
                                Image(systemName: "plus.circle")
                                Text("Add Custom Team")
                            }
                            .foregroundColor(.blue)
                        }
                    }
                }
                
                // App Info
                Section(header: Text("About")) {
                    HStack {
                        Text("App Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    
                    Link(destination: URL(string: "https://www.api-football.com")!) {
                        HStack {
                            Text("Powered by API-Sports")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                    }
                }
                
                // Account Actions
                Section {
                    Button {
                        showLogoutConfirm = true
                    } label: {
                        HStack {
                            Image(systemName: "arrow.right.square")
                            Text("Logout")
                        }
                        .foregroundColor(.orange)
                    }
                    
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("Delete Account")
                        }
                        .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Profile")
            .alert("Add Custom Team", isPresented: $showAddRival) {
                TextField("Team Name", text: $newRivalName)
                
                Button("Cancel", role: .cancel) {
                    newRivalName = ""
                }
                
                Button("Add") {
                    addRival()
                }
                .disabled(newRivalName.trimmingCharacters(in: .whitespaces).isEmpty)
            } message: {
                Text("Enter the name of a team you want to hatewatch")
            }
            .confirmationDialog("Logout", isPresented: $showLogoutConfirm) {
                Button("Logout", role: .destructive) {
                    logout()
                }
            } message: {
                Text("Are you sure you want to logout?")
            }
            .confirmationDialog("Delete Account", isPresented: $showDeleteConfirm) {
                Button("Delete Account", role: .destructive) {
                    deleteAccount()
                }
            } message: {
                Text("This action cannot be undone. All your data will be permanently deleted.")
            }
        }
    }
    
    // MARK: - Actions
    
    private func addRival() {
        let teamName = newRivalName.trimmingCharacters(in: .whitespaces)
        guard !teamName.isEmpty else { return }
        
        Task {
            await authViewModel.addCustomRival(teamName)
            newRivalName = ""
        }
    }
    
    private func removeRival(_ teamName: String) {
        Task {
            await authViewModel.removeCustomRival(teamName)
        }
    }
    
    private func logout() {
        Task {
            await authViewModel.logout()
        }
    }
    
    private func deleteAccount() {
        Task {
            await authViewModel.deleteAccount()
        }
    }
}

#Preview {
    ProfileTab()
        .environmentObject(AuthViewModel())
}

