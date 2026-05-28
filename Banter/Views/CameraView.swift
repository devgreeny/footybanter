//
//  CameraView.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import SwiftUI

struct CameraView: View {
    @StateObject private var cameraManager = CameraManager()
    @ObservedObject var momentStore = BanterMomentStore.shared
    @Environment(\.dismiss) var dismiss
    
    // Match context passed from notification
    let rivalTeam: String
    let score: String
    let minute: Int
    let matchId: Int
    
    // Timer state
    @State private var timeRemaining: Int = 120 // 2 minutes
    @State private var timer: Timer?
    @State private var showSuccessMessage = false
    @State private var isProcessing = false
    
    var body: some View {
        ZStack {
            // Camera Preview
            if cameraManager.isCameraAuthorized {
                CameraPreview(cameraManager: cameraManager)
                    .ignoresSafeArea()
            } else {
                Color.black
                    .ignoresSafeArea()
                VStack(spacing: 20) {
                    Image(systemName: "video.slash")
                        .font(.system(size: 60))
                        .foregroundColor(.white)
                    Text("Camera Access Required")
                        .font(.title2)
                        .foregroundColor(.white)
                    Text("Please enable camera access in Settings")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            
            // Overlay UI
            VStack {
                // Top bar with match context and timer
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("🔥 Banter Time!")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("\(rivalTeam) \(score) (\(minute)')")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.9))
                    }
                    
                    Spacer()
                    
                    // Timer
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.3), lineWidth: 4)
                            .frame(width: 60, height: 60)
                        
                        Circle()
                            .trim(from: 0, to: CGFloat(timeRemaining) / 120.0)
                            .stroke(timerColor, lineWidth: 4)
                            .frame(width: 60, height: 60)
                            .rotationEffect(.degrees(-90))
                            .animation(.linear(duration: 1), value: timeRemaining)
                        
                        Text(timeString)
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                    }
                }
                .padding()
                .background(Color.black.opacity(0.5))
                
                Spacer()
                
                // Capture button and controls
                VStack(spacing: 20) {
                    // Instructions
                    if !cameraManager.isCapturing && capturedFrontPhoto == nil {
                        Text("On Mac: Takes back photo, then front photo")
                            .font(.caption)
                            .foregroundColor(.white)
                            .padding(.horizontal)
                            .padding(.vertical, 8)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(8)
                    }
                    
                    // Capture button
                    Button {
                        capturePhotos()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color.white)
                                .frame(width: 80, height: 80)
                            
                            Circle()
                                .stroke(Color.white, lineWidth: 4)
                                .frame(width: 90, height: 90)
                            
                            if cameraManager.isCapturing {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .black))
                            }
                        }
                    }
                    .disabled(cameraManager.isCapturing || isProcessing)
                    .opacity(cameraManager.isCapturing || isProcessing ? 0.5 : 1.0)
                    
                    // Close button
                    Button {
                        dismiss()
                    } label: {
                        Text("Close")
                            .font(.headline)
                            .foregroundColor(.white)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(20)
                    }
                }
                .padding(.bottom, 40)
            }
            
            // Success message
            if showSuccessMessage {
                VStack(spacing: 16) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.green)
                    
                    Text("Banter Moment Saved!")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Check the Banter tab to see it")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(40)
                .background(Color(UIColor.systemBackground))
                .cornerRadius(20)
                .shadow(radius: 20)
            }
        }
        .onAppear {
            startTimer()
            // Check authorization first
            cameraManager.checkCameraAuthorization()
            
            // Wait a moment for authorization to complete, then start camera
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                if cameraManager.isCameraAuthorized {
                    cameraManager.startSession()
                    print("📸 Camera session started")
                } else {
                    print("⚠️ Camera not authorized yet")
                }
            }
        }
        .onChange(of: cameraManager.isCameraAuthorized) { oldValue, isAuthorized in
            // Start camera when authorization is granted
            if isAuthorized && cameraManager.captureSession == nil {
                print("✅ Camera authorized - starting session")
                cameraManager.startSession()
            }
        }
        .onDisappear {
            stopTimer()
            cameraManager.stopSession()
        }
    }
    
    // MARK: - Helper Properties
    
    private var timerColor: Color {
        if timeRemaining > 60 {
            return .green
        } else if timeRemaining > 30 {
            return .orange
        } else {
            return .red
        }
    }
    
    private var timeString: String {
        let minutes = timeRemaining / 60
        let seconds = timeRemaining % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    private var capturedFrontPhoto: UIImage? {
        cameraManager.capturedFrontPhoto
    }
    
    private var capturedBackPhoto: UIImage? {
        cameraManager.capturedBackPhoto
    }
    
    // MARK: - Actions
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            if timeRemaining > 0 {
                timeRemaining -= 1
            } else {
                // Time's up!
                stopTimer()
                dismiss()
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func capturePhotos() {
        cameraManager.captureBothPhotos { frontPhoto, backPhoto in
            DispatchQueue.main.async {
                guard let frontPhoto = frontPhoto,
                      let backPhoto = backPhoto else {
                    print("❌ Failed to capture photos")
                    return
                }
                
                isProcessing = true
                
                // Save to store
                momentStore.saveMoment(
                    rivalTeam: rivalTeam,
                    score: score,
                    minute: minute,
                    matchId: matchId,
                    frontPhoto: frontPhoto,
                    backPhoto: backPhoto
                )
                
                // Show success and dismiss
                showSuccessMessage = true
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Preview

#Preview {
    CameraView(
        rivalTeam: "Chelsea",
        score: "0-1",
        minute: 23,
        matchId: 12345
    )
}

