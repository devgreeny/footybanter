//
//  GiphyPickerView.swift
//  Banter
//
//  GIF picker using Giphy SDK
//

import SwiftUI
import GiphyUISDK

// MARK: - Giphy Configuration

struct GiphyConfig {
    // Get your API key at https://developers.giphy.com/
    static let apiKey = "FWi7DPbyuOBcrd844FFgFL2bUnrxIFvK"
    
    static func configure() {
        Giphy.configure(apiKey: apiKey)
    }
}

// MARK: - Giphy Picker View (SwiftUI Wrapper)

struct GiphyPickerView: View {
    @Environment(\.dismiss) var dismiss
    let onSelect: (String) -> Void
    
    var body: some View {
        GiphyViewControllerRepresentable(
            onSelect: { url in
                onSelect(url)
                dismiss()
            },
            onDismiss: {
                dismiss()
            }
        )
        .ignoresSafeArea()
    }
}

// MARK: - UIKit Wrapper

struct GiphyViewControllerRepresentable: UIViewControllerRepresentable {
    let onSelect: (String) -> Void
    let onDismiss: () -> Void
    
    func makeUIViewController(context: Context) -> GiphyViewController {
        // Configure Giphy
        GiphyConfig.configure()
        
        let giphy = GiphyViewController()
        giphy.mediaTypeConfig = [.gifs, .stickers, .recents]
        giphy.theme = GPHTheme(type: .automatic)
        giphy.stickerColumnCount = GPHStickerColumnCount.three
        giphy.rating = .ratedPG13
        giphy.renditionType = .fixedWidth
        giphy.delegate = context.coordinator
        giphy.showConfirmationScreen = false
        
        return giphy
    }
    
    func updateUIViewController(_ uiViewController: GiphyViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect, onDismiss: onDismiss)
    }
    
    class Coordinator: NSObject, GiphyDelegate {
        let onSelect: (String) -> Void
        let onDismiss: () -> Void
        
        init(onSelect: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
            self.onSelect = onSelect
            self.onDismiss = onDismiss
        }
        
        func didSelectMedia(giphyViewController: GiphyViewController, media: GPHMedia, contentType: GPHContentType) {
            // Get the GIF URL (use fixed width for good quality + reasonable size)
            if let gifUrl = media.url(rendition: .fixedWidth, fileType: .gif) {
                onSelect(gifUrl)
            } else if let webpUrl = media.url(rendition: .fixedWidth, fileType: .webp) {
                onSelect(webpUrl)
            }
        }
        
        func didDismiss(controller: GiphyViewController?) {
            onDismiss()
        }
    }
}

// MARK: - Compact GIF View (for threads) - Animated using WebView

struct CompactGifView: View {
    let url: String
    
    var body: some View {
        AnimatedGifView(url: url)
            .frame(width: 200, height: 150)
            .cornerRadius(8)
    }
}

// MARK: - Animated GIF using WKWebView

import WebKit

struct AnimatedGifView: UIViewRepresentable {
    let url: String
    
    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.scrollView.isScrollEnabled = false
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        return webView
    }
    
    func updateUIView(_ webView: WKWebView, context: Context) {
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                * { margin: 0; padding: 0; }
                body { 
                    background: transparent;
                    display: flex;
                    align-items: center;
                    justify-content: flex-start;
                    height: 100vh;
                    overflow: hidden;
                }
                img { 
                    max-width: 100%;
                    max-height: 100%;
                    border-radius: 8px;
                    object-fit: contain;
                }
            </style>
        </head>
        <body>
            <img src="\(url)" />
        </body>
        </html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }
}

// MARK: - Preview

#Preview {
    GiphyPickerView { url in
        print("Selected: \(url)")
    }
}
