//
//  BanterMomentCard.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

struct BanterMomentCard: View {
    let moment: BanterMoment
    let userTeamLogo: String?
    let username: String?
    var homeTeamLogo: String? = nil  // For prediction badge
    var awayTeamLogo: String? = nil  // For prediction badge
    var onDelete: (() -> Void)? = nil
    
    @State private var backPhoto: UIImage?
    @State private var frontPhoto: UIImage?
    @State private var isSwapped = false  // Track if images are swapped
    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false
    
    /// Check if current user owns this banter
    private var isOwnBanter: Bool {
        moment.userId == FirebaseManager.shared.currentUserId
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // User posting info - @username with team logo
            HStack(spacing: 6) {
                // Display username (prioritize passed-in username, then moment.username, then fallbacks)
                if let displayUsername = username ?? moment.username {
                    Text("@\(displayUsername)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                } else if let userId = moment.userId,
                          userId == FirebaseManager.shared.currentUserId,
                          let currentUsername = UserPreferences.shared.username {
                    Text("@\(currentUsername)")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                } else {
                    Text("@\(moment.userId?.prefix(6) ?? "user")")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                }
                
                // Display user's team logo
                if let teamLogo = userTeamLogo {
                    TeamLogo(logoURL: teamLogo, size: 20)
                } else {
                    Circle()
                        .fill(Color.orange.opacity(0.2))
                        .frame(width: 20, height: 20)
                        .overlay(
                            Text("⚽")
                                .font(.system(size: 10))
                        )
                }
                
                Spacer()
                
                // Delete button (only for own posts)
                if isOwnBanter {
                    Menu {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Delete Banter", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(.secondary)
                            .padding(8)
                    }
                }
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 6)
            
            // Caption (the banter!)
            if let caption = moment.caption, !caption.isEmpty {
                Text(caption)
                    .font(.body)
                    .foregroundColor(.primary)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.tertiarySystemBackground))
                    .cornerRadius(12)
                    .padding(.horizontal)
            }
            
            // Dual photo display (front + back camera) - BeReal style swap
            ZStack(alignment: .topLeading) {
                // Main photo (back camera by default, front when swapped)
                if let mainPhoto = isSwapped ? frontPhoto : backPhoto {
                    Image(uiImage: mainPhoto)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(height: 400)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: 400)
                        .overlay(
                            Image(systemName: "photo")
                                .font(.system(size: 40))
                                .foregroundColor(.gray)
                        )
                }
                
                // Score prediction badge (bottom-right) - only show if prediction exists
                if let prediction = moment.scorePrediction, !prediction.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            PredictionBadge(
                                prediction: prediction,
                                homeTeamLogo: homeTeamLogo,
                                awayTeamLogo: awayTeamLogo
                            )
                            .padding(12)
                        }
                    }
                    .frame(height: 400)
                }
                
                // PIP photo (front camera by default, back when swapped) - tappable
                if let pipPhoto = isSwapped ? backPhoto : frontPhoto {
                    Image(uiImage: pipPhoto)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 120, height: 160)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.white, lineWidth: 3)
                        )
                        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
                        .padding(12)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                isSwapped.toggle()
                            }
                        }
                } else {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 120, height: 160)
                        .overlay(
                            Image(systemName: "person.crop.circle")
                                .font(.system(size: 30))
                                .foregroundColor(.gray)
                        )
                        .padding(12)
                }
            }
            
            // Voting buttons
            HStack(spacing: 20) {
                VoteButtons(banter: moment)
                
                Spacer()
            }
            .padding(.horizontal)
            
            // Footer with timestamp
            HStack {
                Text(moment.relativeTimeString)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Spacer()
            }
            .padding(.horizontal)
            .padding(.bottom, 12)
        }
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .confirmationDialog(
            "Delete this banter?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                deleteBanter()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
        .overlay {
            if isDeleting {
                ZStack {
                    Color.black.opacity(0.5)
                    ProgressView()
                        .tint(.white)
                }
                .cornerRadius(16)
            }
        }
        .task {
            // Load photos asynchronously
            backPhoto = await moment.loadBackPhoto()
            frontPhoto = await moment.loadFrontPhoto()
        }
    }
    
    private func deleteBanter() {
        isDeleting = true
        Task {
            do {
                try await BanterManager.shared.deleteBanter(momentId: moment.id.uuidString)
                await MainActor.run {
                    isDeleting = false
                    onDelete?()
                }
            } catch {
                await MainActor.run {
                    isDeleting = false
                    print("❌ Failed to delete banter: \(error)")
                }
            }
        }
    }
}

// MARK: - Full Screen View

struct BanterMomentFullScreenView: View {
    let moment: BanterMoment
    @Environment(\.dismiss) var dismiss
    @State private var backPhoto: UIImage?
    @State private var frontPhoto: UIImage?
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // Match context
                    VStack(spacing: 8) {
                        Text(moment.matchContext)
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text(moment.timestamp, style: .date)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text(moment.timestamp, style: .time)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                    
                    // Back camera photo
                    VStack(alignment: .leading, spacing: 8) {
                        Text("📷 Back Camera")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        if let backPhoto = backPhoto {
                            Image(uiImage: backPhoto)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .cornerRadius(12)
                                .padding(.horizontal)
                        }
                    }
                    
                    // Front camera photo
                    VStack(alignment: .leading, spacing: 8) {
                        Text("🤳 Front Camera")
                            .font(.headline)
                            .padding(.horizontal)
                        
                        if let frontPhoto = frontPhoto {
                            Image(uiImage: frontPhoto)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .cornerRadius(12)
                                .padding(.horizontal)
                        }
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("Banter Moment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            // Load photos asynchronously
            backPhoto = await moment.loadBackPhoto()
            frontPhoto = await moment.loadFrontPhoto()
        }
    }
}

// MARK: - Preview

#Preview {
    BanterMomentCard(
        moment: BanterMoment(
            rivalTeam: "Chelsea",
            score: "0-1",
            minute: 23,
            matchId: 12345,
            frontPhotoPath: "test_front.jpg",
            backPhotoPath: "test_back.jpg"
        ),
        userTeamLogo: nil,
        username: nil
    )
    .padding()
}

