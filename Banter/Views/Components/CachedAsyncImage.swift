//
//  CachedAsyncImage.swift
//  Banter
//
//  Reusable cached image component for team and league logos
//

import SwiftUI

struct CachedAsyncImage<Content: View, Placeholder: View>: View {
    let url: URL?
    let content: (Image) -> Content
    let placeholder: () -> Placeholder
    
    init(
        url: URL?,
        @ViewBuilder content: @escaping (Image) -> Content,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.url = url
        self.content = content
        self.placeholder = placeholder
    }
    
    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .empty:
                placeholder()
            case .success(let image):
                content(image)
            case .failure:
                placeholder()
            @unknown default:
                placeholder()
            }
        }
    }
}

// MARK: - Convenience Initializers

extension CachedAsyncImage where Placeholder == Color {
    init(url: URL?, @ViewBuilder content: @escaping (Image) -> Content) {
        self.url = url
        self.content = content
        self.placeholder = { Color.gray.opacity(0.2) }
    }
}

// MARK: - Team Logo Component

struct TeamLogo: View {
    let logoURL: String?
    let size: CGFloat
    
    init(logoURL: String?, size: CGFloat = 40) {
        self.logoURL = logoURL
        self.size = size
    }
    
    var body: some View {
        if let urlString = logoURL, let url = URL(string: urlString) {
            CachedAsyncImage(url: url) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: size, height: size)
                    .overlay(
                        Image(systemName: "shield.fill")
                            .foregroundColor(.gray)
                            .font(.system(size: size * 0.4))
                    )
            }
        } else {
            Circle()
                .fill(Color.gray.opacity(0.2))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "shield.fill")
                        .foregroundColor(.gray)
                        .font(.system(size: size * 0.4))
                )
        }
    }
}

// MARK: - League Logo Component

struct LeagueLogo: View {
    let logoURL: String?
    let leagueName: String?
    let size: CGFloat
    
    init(logoURL: String?, leagueName: String? = nil, size: CGFloat = 24) {
        self.logoURL = logoURL
        self.leagueName = leagueName
        self.size = size
    }
    
    private var isUCL: Bool {
        leagueName?.contains("Champions League") ?? false
    }
    
    var body: some View {
        if isUCL {
            // Custom UCL badge (no logo in API)
            ZStack {
                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            colors: [Color.blue, Color.blue.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                
                Text("UCL")
                    .font(.system(size: size * 0.35, weight: .black))
                    .foregroundColor(.white)
            }
        } else if let urlString = logoURL, let url = URL(string: urlString) {
            CachedAsyncImage(url: url) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } placeholder: {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: size, height: size)
                    .overlay(
                        Image(systemName: "sportscourt.fill")
                            .foregroundColor(.gray)
                            .font(.system(size: size * 0.5))
                    )
            }
        } else {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.2))
                .frame(width: size, height: size)
                .overlay(
                    Image(systemName: "sportscourt.fill")
                        .foregroundColor(.gray)
                        .font(.system(size: size * 0.5))
                )
        }
    }
}

