//
//  UserProfileView.swift
//  Banter
//
//  Profile view for a friend user
//

import SwiftUI

struct UserProfileView: View {
    let friend: Friend
    @Environment(\.dismiss) private var dismiss
    @StateObject private var friendManager = FriendManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Profile Header
                    VStack(spacing: 16) {
                        // Team Badge (large)
                        ZStack {
                            Circle()
                                .fill(Color.purple.opacity(0.2))
                                .frame(width: 100, height: 100)
                            
                            Text(friend.selectedTeamName.prefix(2))
                                .font(.system(size: 40))
                                .fontWeight(.bold)
                                .foregroundColor(.purple)
                        }
                        
                        // Username
                        Text(friend.username)
                            .font(.title)
                            .fontWeight(.bold)
                        
                        // Team Name
                        Text(friend.selectedTeamName)
                            .font(.title3)
                            .foregroundColor(.secondary)
                        
                        // Friend Status
                        if friendManager.isFriend(userId: friend.id) {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Friends")
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.green)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(20)
                        }
                    }
                    .padding(.top, 20)
                    
                    Divider()
                    
                    // Stats Section
                    statsSection
                    
                    Divider()
                    
                    // Recent Moments Section (placeholder)
                    recentMomentsSection
                    
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    if friendManager.isFriend(userId: friend.id) {
                        Menu {
                            Button(role: .destructive) {
                                Task {
                                    try? await friendManager.removeFriend(friend)
                                    dismiss()
                                }
                            } label: {
                                Label("Remove Friend", systemImage: "person.fill.xmark")
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                    }
                }
            }
        }
    }
    
    // MARK: - Stats Section
    
    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stats")
                .font(.headline)
                .fontWeight(.bold)
            
            HStack(spacing: 20) {
                StatCard(title: "Moments", value: "0")
                StatCard(title: "Matches", value: "0")
                StatCard(title: "Friends", value: "\(friendManager.friends.count)")
            }
        }
    }
    
    // MARK: - Recent Moments Section
    
    private var recentMomentsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Moments")
                .font(.headline)
                .fontWeight(.bold)
            
            Text("Coming soon...")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 40)
        }
    }
}

// MARK: - Stat Card

struct StatCard: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 8) {
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
            
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

#Preview {
    UserProfileView(
        friend: Friend(
            id: "123",
            username: "testuser",
            selectedTeamId: 42,
            selectedTeamName: "Arsenal"
        )
    )
}
