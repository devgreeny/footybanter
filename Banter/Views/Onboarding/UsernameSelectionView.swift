//
//  UsernameSelectionView.swift
//  Banter
//
//  Username selection view with real-time uniqueness validation
//

import SwiftUI

struct UsernameSelectionView: View {
    @Binding var username: String
    @Binding var isValid: Bool
    
    @State private var isChecking = false
    @State private var availabilityMessage: String?
    @State private var isAvailable = false
    
    private let minLength = 3
    private let maxLength = 20
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 12) {
                Text("Choose Your Username")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Lowercase letters and numbers only")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 20)
            .padding(.bottom, 24)
            .padding(.horizontal)
            
            // Input Section
            List {
                Section {
                    HStack {
                        TextField("username", text: $username)
                            .textFieldStyle(.plain)
                            .font(.body)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .onChange(of: username) { _, newValue in
                                // Force lowercase
                                username = newValue.lowercased()
                                validateAndCheckUsername()
                            }
                        
                        if isChecking {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else if !username.isEmpty {
                            Image(systemName: isAvailable ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(isAvailable ? .green : .red)
                        }
                    }
                } footer: {
                    if let message = availabilityMessage {
                        Text(message)
                            .foregroundColor(isAvailable ? .green : .red)
                    } else {
                        Text("Your unique username")
                    }
                }
                
                // Requirements Section
                Section {
                    RequirementRow(
                        text: "\(minLength)-\(maxLength) characters",
                        isMet: username.count >= minLength && username.count <= maxLength
                    )
                    RequirementRow(
                        text: "Lowercase & numbers only",
                        isMet: isLowercaseAndNumbersOnly(username)
                    )
                    RequirementRow(
                        text: "No spaces or special characters",
                        isMet: !username.contains(" ") && username.range(of: "[^a-z0-9]", options: .regularExpression) == nil
                    )
                } header: {
                    Text("Requirements")
                }
            }
            .listStyle(.insetGrouped)
        }
        .onAppear {
            // Initial validation if username is pre-filled
            if !username.isEmpty {
                validateAndCheckUsername()
            }
        }
    }
    
    // MARK: - Validation Logic
    
    private func validateAndCheckUsername() {
        // Reset state
        availabilityMessage = nil
        isValid = false
        isAvailable = false
        
        // Check basic requirements
        guard username.count >= minLength else {
            availabilityMessage = "Username too short"
            return
        }
        
        guard username.count <= maxLength else {
            availabilityMessage = "Username too long"
            return
        }
        
        guard isLowercaseAndNumbersOnly(username) else {
            availabilityMessage = "Only lowercase letters and numbers allowed"
            return
        }
        
        guard !username.contains(" ") else {
            availabilityMessage = "No spaces allowed"
            return
        }
        
        // Check for special characters
        if username.range(of: "[^a-z0-9]", options: .regularExpression) != nil {
            availabilityMessage = "No special characters allowed"
            return
        }
        
        // Check availability on Firebase
        checkUsernameAvailability()
    }
    
    private func isLowercaseAndNumbersOnly(_ text: String) -> Bool {
        return text.range(of: "^[a-z0-9]+$", options: .regularExpression) != nil
    }
    
    private func checkUsernameAvailability() {
        isChecking = true
        
        Task {
            do {
                let available = try await EnhancedFirebaseManager.shared.isUsernameAvailable(username)
                
                await MainActor.run {
                    isChecking = false
                    isAvailable = available
                    
                    if available {
                        availabilityMessage = "✓ Username is available"
                        isValid = true
                    } else {
                        availabilityMessage = "✗ Username is taken"
                        isValid = false
                    }
                }
            } catch {
                print("❌ Username check error: \(error)")
                await MainActor.run {
                    isChecking = false
                    // For now, allow any valid username format (skip availability check)
                    availabilityMessage = "⚠️ Couldn't verify - proceeding anyway"
                    isValid = true // Allow the user to continue
                }
            }
        }
    }
}

// MARK: - Requirement Row

struct RequirementRow: View {
    let text: String
    let isMet: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isMet ? "checkmark.circle.fill" : "circle")
                .foregroundColor(isMet ? .green : .secondary)
            
            Text(text)
                .foregroundColor(.primary)
        }
    }
}

// MARK: - Preview

#Preview {
    UsernameSelectionView(
        username: .constant(""),
        isValid: .constant(false)
    )
}
