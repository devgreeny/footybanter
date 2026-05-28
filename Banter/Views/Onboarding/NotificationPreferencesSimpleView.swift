//
//  NotificationPreferencesSimpleView.swift
//  Banter
//
//  Simple 3-option notification preferences
//

import SwiftUI

struct NotificationPreferencesSimpleView: View {
    @Binding var settings: NotificationSettings
    
    var body: some View {
        VStack(spacing: 32) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 56))
                    .foregroundColor(.blue)
                
                Text("Notifications")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("How much do you want to know?")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, 40)
            
            // Options
            VStack(spacing: 16) {
                ForEach(NotificationLevel.allCases) { level in
                    NotificationOptionCard(
                        level: level,
                        isSelected: settings.level == level,
                        onTap: { settings.level = level }
                    )
                }
            }
            .padding(.horizontal, 24)
            
            Spacer()
            
            // Footer hint
            Text("You can change this anytime in Settings")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.bottom, 20)
        }
    }
}

// MARK: - Option Card

struct NotificationOptionCard: View {
    let level: NotificationLevel
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Icon
                Image(systemName: level.icon)
                    .font(.title2)
                    .foregroundColor(isSelected ? .white : .blue)
                    .frame(width: 44, height: 44)
                    .background(isSelected ? Color.blue : Color.blue.opacity(0.1))
                    .clipShape(Circle())
                
                // Text
                VStack(alignment: .leading, spacing: 4) {
                    Text(level.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text(level.description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    if isSelected {
                        Text(level.detailedDescription)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                }
                
                Spacer()
                
                // Checkmark
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(isSelected ? Color.blue.opacity(0.1) : Color(.systemGray6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? Color.blue : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    NotificationPreferencesSimpleView(
        settings: .constant(NotificationSettings.default)
    )
}
