//
//  VisibilitySelector.swift
//  Banter
//
//  Selector for choosing banter visibility (Friends Only, Public, or Both)
//

import SwiftUI

enum BanterVisibility: String, CaseIterable, Identifiable {
    case friendsOnly = "Friends"
    case publicOnly = "Public"
    case both = "Both"
    
    var id: String { rawValue }
    
    var icon: String {
        switch self {
        case .friendsOnly: return "person.2.fill"
        case .publicOnly: return "globe"
        case .both: return "person.2.badge.gearshape.fill"
        }
    }
    
    var color: Color {
        switch self {
        case .friendsOnly: return .blue
        case .publicOnly: return .purple
        case .both: return .green
        }
    }
    
    var description: String {
        switch self {
        case .friendsOnly:
            return "Only your friends can see this"
        case .publicOnly:
            return "Everyone can see this in the public feed"
        case .both:
            return "Share with friends AND the public"
        }
    }
}

struct VisibilitySelector: View {
    @Binding var selectedVisibility: BanterVisibility
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Title
            Text("Who can see this?")
                .font(.headline)
                .fontWeight(.semibold)
            
            // Options
            VStack(spacing: 12) {
                ForEach(BanterVisibility.allCases) { visibility in
                    VisibilityOption(
                        visibility: visibility,
                        isSelected: selectedVisibility == visibility
                    ) {
                        withAnimation(.spring(response: 0.3)) {
                            selectedVisibility = visibility
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(16)
    }
}

struct VisibilityOption: View {
    let visibility: BanterVisibility
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                // Icon
                ZStack {
                    Circle()
                        .fill(isSelected ? visibility.color : Color.gray.opacity(0.3))
                        .frame(width: 50, height: 50)
                    
                    Image(systemName: visibility.icon)
                        .font(.title3)
                        .foregroundColor(.white)
                }
                
                // Label and description
                VStack(alignment: .leading, spacing: 4) {
                    Text(visibility.rawValue)
                        .font(.headline)
                        .fontWeight(isSelected ? .bold : .semibold)
                        .foregroundColor(.primary)
                    
                    Text(visibility.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                }
                
                Spacer()
                
                // Checkmark
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundColor(visibility.color)
                }
            }
            .padding()
            .background(isSelected ? visibility.color.opacity(0.1) : Color(.tertiarySystemGroupedBackground))
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? visibility.color : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Compact inline selector (for camera view) - just bubbles, no label
struct CompactVisibilitySelector: View {
    @Binding var selectedVisibility: BanterVisibility
    
    var body: some View {
        HStack(spacing: 10) {
            ForEach(BanterVisibility.allCases) { visibility in
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        selectedVisibility = visibility
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: visibility.icon)
                            .font(.caption)
                        
                        Text(visibility.rawValue)
                            .font(.caption)
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(selectedVisibility == visibility ? .white : .white.opacity(0.7))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        selectedVisibility == visibility 
                            ? visibility.color 
                            : Color.white.opacity(0.2)
                    )
                    .cornerRadius(20)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    VStack(spacing: 30) {
        VisibilitySelector(selectedVisibility: .constant(.friendsOnly))
            .padding()
        
        CompactVisibilitySelector(selectedVisibility: .constant(.publicOnly))
            .padding()
            .background(Color.black)
    }
}

