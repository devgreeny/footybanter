//
//  BanterCameraView.swift
//  Banter
//
//  Dual-camera capture for banter moments with simultaneous front+back capture
//

import SwiftUI
import Combine
import AVFoundation
import AVKit
import PhotosUI

/// Camera view for capturing banter moments with simultaneous dual-camera capture
struct BanterCameraView: View {
    let matchEvent: MatchEvent? // Optional for pre-match banter
    let match: Match
    let targetFriendNames: [String]? // NEW: Who you're bantering
    
    // Pre-match if no event OR if the event is at minute 0
    private var isPreMatch: Bool {
        matchEvent == nil || matchEvent?.minute == 0
    }
    
    @Environment(\.dismiss) var dismiss
    @StateObject private var banterManager = BanterManager.shared
    @StateObject private var dualCameraManager = DualCameraManager()
    @StateObject private var fallbackCameraManager = CameraManager() // Fallback for older devices
    
    // Captured media
    @State private var compositeImage: UIImage?
    @State private var frontPhoto: UIImage?
    @State private var backPhoto: UIImage?
    
    // UI state
    @State private var caption: String = ""
    @State private var scorePrediction: String = ""
    @State private var homeScore: Int = 0
    @State private var awayScore: Int = 0
    // All posts are now public - no visibility choice
    @State private var showingPreview = false
    @State private var isPosting = false
    @State private var errorMessage: String?
    @State private var showFallbackWarning = false
    
    // Timer and timing metadata
    @State private var timeRemaining: TimeInterval = 0
    @State private var timerColor: Color = .green
    @State private var isOnTime: Bool = true
    @State private var isLate: Bool = false
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    // Retake tracking
    @State private var retakeCount: Int = 0
    private let maxRetakes = 3
    @State private var isCameraLoading = true
    @State private var previewRefreshTrigger = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Top bar with timer and close
                topBarView
                
                // Camera preview or captured media
                ZStack {
                if showingPreview {
                    previewView
                    } else {
                        // Always show camera preview
                        if usesDualCamera {
                            DualCameraPreview(cameraManager: dualCameraManager)
                                .id(previewRefreshTrigger)
                        } else {
                            CameraPreview(cameraManager: fallbackCameraManager)
                                .id(previewRefreshTrigger)
                    }
                    
                    // Loading overlay
                    if isCameraLoading {
                        ZStack {
                            Color.black.opacity(0.9)
                            .ignoresSafeArea()
                        
                            VStack(spacing: 16) {
                        ProgressView()
                                    .scaleEffect(1.8)
                            .tint(.white)
                                
                                Text("Opening Camera...")
                                    .font(.headline)
                            .foregroundColor(.white)
                            }
                        }
                    }
                    }
                }
                
                // Bottom controls
                bottomControlsView
            }
            
            // Fallback warning overlay
            if showFallbackWarning {
                fallbackWarningView
            }
            
            // Posting progress overlay
            if isPosting {
                postingOverlay
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            // DEBUG: Log what data the camera received
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("🎥 CAMERA OPENED WITH:")
            print("   match: \(match.teams.home.name) vs \(match.teams.away.name)")
            print("   matchEvent: \(matchEvent?.id ?? "NIL")")
            print("   matchEvent.minute: \(matchEvent?.minute ?? -999)")
            print("   matchEvent.description: \(matchEvent?.description ?? "NIL")")
            print("   isPreMatch: \(isPreMatch)")
            print("   targetFriendNames: \(targetFriendNames ?? [])")
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            
            calculateTimeRemaining()
            setupCamera()
        }
        .onDisappear {
            stopCamera()
        }
        .onReceive(timer) { _ in
            calculateTimeRemaining()
        }
        .onReceive(dualCameraManager.$previewLayersReady) { isReady in
            if isReady {
                    isCameraLoading = false
            } else if dualCameraManager.isSessionRunning {
                isCameraLoading = true
            }
        }
        .onReceive(fallbackCameraManager.$previewLayersReady) { isReady in
            if isReady {
                    isCameraLoading = false
            } else if fallbackCameraManager.isSessionRunning {
                isCameraLoading = true
            }
        }
        .alert("Error", isPresented: .constant(errorMessage != nil)) {
            Button("OK") {
                errorMessage = nil
            }
        } message: {
            if let error = errorMessage {
                Text(error)
            }
        }
    }
    
    // MARK: - Camera Setup
    
    private var usesDualCamera: Bool {
        dualCameraManager.supportsMultiCam()
    }
    
    private func setupCamera() {
        isCameraLoading = true
        
        // Check camera permission status first
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        switch status {
        case .authorized:
            // Permission already granted, start camera
            startCameraSession()
            
        case .notDetermined:
            // Request permission first time
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.startCameraSession()
                    } else {
                        self.isCameraLoading = false
                        self.errorMessage = "Camera access is required to post banters. Please enable camera access in Settings."
                    }
                }
            }
            
        case .denied, .restricted:
            // Permission denied
            isCameraLoading = false
            errorMessage = "Camera access is required to post banters. Please enable camera access in Settings."
            
        @unknown default:
            isCameraLoading = false
            errorMessage = "Unable to access camera. Please try again."
        }
    }
    
    private func startCameraSession() {
        // Ensure preview layers are marked as not ready
        dualCameraManager.previewLayersReady = false
        fallbackCameraManager.previewLayersReady = false
        
        // Run camera setup on background thread to avoid blocking UI
        DispatchQueue.global(qos: .userInitiated).async {
            if self.usesDualCamera {
                self.dualCameraManager.startSession()
            } else {
                self.fallbackCameraManager.startSession()
                
                DispatchQueue.main.async {
                    self.showFallbackWarning = true
                }
            }
        }
    }
    
    private func stopCamera() {
        // Pause instead of stop to allow quick resume
        if usesDualCamera {
            dualCameraManager.pauseSession()
        } else {
            fallbackCameraManager.stopSession()
        }
    }
    
    // MARK: - Top Bar
    
    private var topBarView: some View {
        HStack {
            // Close button
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .shadow(radius: 2)
            }
            
            Spacer()
            
            // Timer (only for live matches)
            if !isPreMatch {
                    timerView
            }
        }
        .padding()
    }
    
    // Match info banner - shows which match this banter is for
    private var matchInfoBanner: some View {
        VStack(spacing: 4) {
            Text(matchEvent?.description ?? "Pre-Match Banter")
                .font(.caption)
                .foregroundColor(.white.opacity(0.7))
            
            HStack(spacing: 8) {
                Text(match.teams.home.name)
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                
                Text("vs")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.5))
                
                Text(match.teams.away.name)
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
            }
            
            // Show match date/time for pre-match
            if isPreMatch {
                let matchDate = Date(timeIntervalSince1970: TimeInterval(match.timestamp))
                Text(matchDate.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2)
                    .foregroundColor(.blue)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.3), Color.purple.opacity(0.3)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }
    
    // Friend banner showing who you're bantering
    private func friendBanterView(friendNames: [String]) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "flame.fill")
                .foregroundColor(.orange)
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Bantering")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.7))
                
                Text(friendNames.joined(separator: ", "))
                    .font(.headline)
                    .fontWeight(.bold)
                    .foregroundColor(.orange)
            }
            
            Spacer()
        }
        .padding()
        .background(
            LinearGradient(
                colors: [Color.orange.opacity(0.3), Color.orange.opacity(0.1)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }
    
    // Score prediction banner - showing the prediction
    private var scorePredictionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            
            Text("Prediction:")
                .font(.caption)
                .foregroundColor(.white)
            
            Text(scorePrediction)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.green)
        }
        .padding(.vertical, 8)
        .padding(.horizontal)
        .frame(maxWidth: .infinity)
        .background(Color.green.opacity(0.3))
    }
    
    private var timerView: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock.fill")
                .font(.caption)
            Text(timeRemainingString)
                .font(.subheadline)
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .foregroundColor(timerColor)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(timerColor.opacity(0.2))
        .cornerRadius(20)
    }
    
    private var timingBadge: some View {
        Group {
            if isOnTime {
                Text("🟢 On-Time")
                    .font(.caption2)
                    .foregroundColor(.green)
            } else if isLate {
                Text("🟡 Late")
                    .font(.caption2)
                    .foregroundColor(.yellow)
            }
        }
    }
    
    // MARK: - Preview (Unified Posting Screen)
    
    private var previewView: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                // Top half: BeReal-style dual photo display (matches posted format)
                ZStack(alignment: .topLeading) {
                    // Main photo (back camera)
                    if let mainPhoto = backPhoto {
                        Image(uiImage: mainPhoto)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: geometry.size.height * 0.5)
                            .frame(maxWidth: .infinity)
                            .background(Color.black.opacity(0.3))
                            .cornerRadius(12)
                    } else if let composite = compositeImage {
                        // Fallback to composite if separate photos not available
                Image(uiImage: composite)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: geometry.size.height * 0.5)
                            .cornerRadius(12)
            } else {
                        Color.gray.opacity(0.3)
                            .frame(height: geometry.size.height * 0.5)
                            .cornerRadius(12)
                    }
                    
                    // PIP photo (front camera) - top left with white border
                    if let pipPhoto = frontPhoto {
                        Image(uiImage: pipPhoto)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 100, height: 130)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(Color.white, lineWidth: 3)
                            )
                            .shadow(color: .black.opacity(0.3), radius: 6, x: 0, y: 3)
                            .padding(10)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                
                // Bottom half: Posting controls
        VStack(spacing: 16) {
                    // Score Prediction (only for pre-match, mandatory)
                    if isPreMatch {
                        VStack(spacing: 8) {
                            Text("Predict the Score")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.7))
                            
                            InlineScorePrediction(
                                match: match,
                                homeScore: $homeScore,
                                awayScore: $awayScore
                            )
                        }
                    }
                    
                    // Caption field
                    TextField("Add your banter...", text: $caption)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                        .padding(.horizontal)
                    
                    // All posts are public - no visibility selector needed
            
                    // Action buttons
                    HStack(spacing: 12) {
                    // Retake button
                    Button {
                        retake()
                    } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.title2)
                            .foregroundColor(.white)
                                .frame(width: 50, height: 50)
                                .background(Color.white.opacity(0.2))
                                .cornerRadius(25)
                    }
                    .disabled(!canRetake)
                        .opacity(canRetake ? 1.0 : 0.5)
                    
                    // Post button
                    Button {
                            // Set score prediction from inline picker before posting
                            scorePrediction = "\(homeScore)-\(awayScore)"
                        Task {
                            await postBanter()
                        }
                    } label: {
                            HStack {
                        if isPosting {
                            ProgressView()
                                .tint(.white)
                        } else {
                                    Image(systemName: "paperplane.fill")
                                    Text("Post")
                                        .fontWeight(.semibold)
                                }
                            }
                                .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(canPost ? Color.blue : Color.gray.opacity(0.5))
                            .cornerRadius(25)
                        }
                    .disabled(!canPost || isPosting)
                    }
                    .padding(.horizontal)
                }
                .padding(.top, 16)
                .padding(.bottom, 8)
            }
        }
    }
    
    // MARK: - Bottom Controls (Camera Mode Only)
    
    @ViewBuilder
    private var bottomControlsView: some View {
        if !showingPreview {
            VStack(spacing: 12) {
                    // Capture button
                    Button {
                        capture()
                    } label: {
                        ZStack {
                            Circle()
                                .stroke(Color.white, lineWidth: 4)
                                .frame(width: 70, height: 70)
                            
                            Circle()
                                .fill(dualCameraManager.isCapturing || fallbackCameraManager.isCapturing ? Color.gray : Color.white)
                                .frame(width: 60, height: 60)
                            
                            if dualCameraManager.isCapturing || fallbackCameraManager.isCapturing {
                                ProgressView()
                                    .tint(.white)
                            }
                        }
                    }
                    .disabled(!canCapture || dualCameraManager.isCapturing || fallbackCameraManager.isCapturing)
                        .opacity(canCapture ? 1.0 : 0.5)
                        
                // Loading message
                if !canCapture && isCameraLoading {
                    Text("Loading camera...")
                                .font(.caption2)
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
    }
    
    // MARK: - Fallback Warning
    
    private var fallbackWarningView: some View {
        VStack {
            Spacer()
            
            VStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundColor(.yellow)
                
                Text("Dual Camera Not Available")
                    .font(.headline)
                    .foregroundColor(.white)
                
                Text("Your device doesn't support simultaneous front and back camera capture. Using sequential mode instead.")
                    .font(.caption)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button("OK") {
                    showFallbackWarning = false
                }
                .padding(.horizontal, 40)
                .padding(.vertical, 10)
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(8)
            }
            .padding()
            .background(Color.black.opacity(0.9))
            .cornerRadius(16)
            .padding()
            
            Spacer()
        }
    }
    
    // MARK: - Posting Overlay
    
    private var postingOverlay: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.2)
                    .tint(.white)
                
                Text("Posting...")
                    .font(.subheadline)
                    .foregroundColor(.white)
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var canCapture: Bool {
        !isCameraLoading && (isPreMatch || timeRemaining > 0)
    }
    
    private var canRetake: Bool {
        retakeCount < maxRetakes && (isPreMatch || timeRemaining > 0)
    }
    
    private var canPost: Bool {
        // For pre-match, prediction is handled inline (always valid since defaults to 0-0)
        if isPreMatch {
            return !isPosting && compositeImage != nil
        }
        // For live match, just check time
        return timeRemaining > 0 && !isPosting && compositeImage != nil
    }
    
    private var timeRemainingString: String {
        let minutes = Int(timeRemaining) / 60
        let seconds = Int(timeRemaining) % 60
        return String(format: "%d:%02d", minutes, seconds)
    }
    
    // MARK: - Actions
    
    private func calculateTimeRemaining() {
        guard let event = matchEvent else {
            // Pre-match banter has no time limit
            timeRemaining = 0
            isOnTime = true
            isLate = false
            timerColor = .blue
            return
        }
        
        let elapsed = Date().timeIntervalSince(event.timestamp)
        let tenMinutes: TimeInterval = 10 * 60
        timeRemaining = max(0, tenMinutes - elapsed)
        
        // Update timing status
        isOnTime = elapsed <= 60
        isLate = elapsed > 60 && elapsed <= 600  // Up to 10 minutes is "late"
        
        // Update timer color
        if timeRemaining > 300 {  // > 5 minutes = green
            timerColor = .green
        } else if timeRemaining > 120 {  // > 2 minutes = yellow
            timerColor = .yellow
        } else {  // < 2 minutes = red
            timerColor = .red
        }
        
        // Auto-dismiss if time runs out
        if timeRemaining == 0 && !isPosting {
            dismiss()
        }
    }
    
    private func capture() {
        if usesDualCamera {
            dualCameraManager.captureSimultaneous { composite, front, back in
                DispatchQueue.main.async {
                    self.compositeImage = composite
                    self.frontPhoto = front
                    self.backPhoto = back
                    self.showingPreview = true
                }
            }
        } else {
            fallbackCameraManager.capturePhoto { image in
                DispatchQueue.main.async {
                    self.compositeImage = image
                    self.frontPhoto = image
                    self.backPhoto = image
                    self.showingPreview = true
                }
            }
        }
    }
    
    private func retake() {
        guard canRetake else { return }
        
        retakeCount += 1
        if usesDualCamera {
            dualCameraManager.incrementRetakeCount()
        }
        
        compositeImage = nil
        frontPhoto = nil
        backPhoto = nil
        showingPreview = false
        caption = ""
    }
    
    private func postBanter() async {
        guard canPost else { return }
        guard let compositeImage = compositeImage,
              let frontPhoto = frontPhoto,
              let backPhoto = backPhoto else {
            errorMessage = "Missing photos"
            return
        }
        
        isPosting = true
        errorMessage = nil
        
        do {
            // Compress images
            guard let compositeData = compositeImage.jpegData(compressionQuality: 0.7),
                  let frontData = frontPhoto.jpegData(compressionQuality: 0.7),
                  let backData = backPhoto.jpegData(compressionQuality: 0.7) else {
                throw BanterError.invalidData
            }
            
            // Determine rival team
            let userTeamId = UserPreferences.shared.selectedTeam?.id ?? 0
            let rivalTeam = (match.teams.home.id == userTeamId) ?
                match.teams.away.name : match.teams.home.name
            
            // For pre-match banter, use match timestamp; otherwise use event timestamp
            let timestamp = matchEvent?.timestamp ?? Date(timeIntervalSince1970: TimeInterval(match.timestamp))
            
            // DEBUG: Log what we're about to post
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            print("📸 POSTING BANTER DEBUG:")
            print("   matchEvent: \(matchEvent?.id ?? "NIL")")
            print("   matchEvent.minute: \(matchEvent?.minute ?? -999)")
            print("   isPreMatch: \(isPreMatch)")
            print("   Will post with minute: \(isPreMatch ? 0 : matchEvent!.minute)")
            print("   Will post with matchEventId: \(matchEvent?.id ?? "NIL")")
            print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            
            // Post to BanterManager
            let banter = try await banterManager.postBanter(
                matchId: match.fixture.id,
                matchEventId: matchEvent?.id,
                eventType: matchEvent?.eventType,
                eventDescription: isPreMatch ? "Pre-Match Banter" : matchEvent?.description,
                eventTimestamp: timestamp,
                rivalTeam: rivalTeam,
                score: isPreMatch ? "0-0" : "\(matchEvent!.homeScore)-\(matchEvent!.awayScore)",
                minute: isPreMatch ? 0 : matchEvent!.minute,
                mediaType: .photo,
                compositePhoto: compositeData,
                frontPhoto: frontData,
                backPhoto: backData,
                videoData: nil,
                videoDuration: nil,
                retakeCount: retakeCount,
                caption: caption.isEmpty ? nil : caption,
                targetFriendNames: targetFriendNames,
                scorePrediction: scorePrediction.isEmpty ? nil : scorePrediction,
                visibility: "public"  // All posts are public now
            )
            
            print("✅ Banter posted: \(banter.id)")
            print("   ⏱️ On-time: \(banter.isOnTime), Late: \(banter.isLate), Retakes: \(banter.retakeCount)")
            
            // Brief delay for user feedback, then auto-dismiss
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
            dismiss()
            
        } catch {
            errorMessage = error.localizedDescription
            isPosting = false
        }
    }
}

// MARK: - Preview

#Preview {
    BanterCameraView(
        matchEvent: MatchEvent(
            id: "test_goal_45",
            matchId: 12345,
            timestamp: Date(),
            minute: 45,
            eventType: .goal,
            description: "Goal by Bukayo Saka",
            teamId: 42,
            teamName: "Arsenal",
            player: "Bukayo Saka",
            assist: "Martin Ødegaard",
            homeScore: 1,
            awayScore: 0,
            detail: "Normal Goal",
            banterCount: 0
        ),
        match: Match(
            id: 12345,
            referee: "Michael Oliver",
            timezone: "UTC",
            date: "2024-11-09T15:00:00+00:00",
            timestamp: Int(Date().timeIntervalSince1970),
            fixture: Fixture(
                id: 12345,
                referee: "Michael Oliver",
                timezone: "UTC",
                date: "2024-11-09T15:00:00+00:00",
                timestamp: Int(Date().timeIntervalSince1970),
                status: MatchStatus(long: "In Play", short: "LIVE", elapsed: 45)
            ),
            league: MatchLeague(id: 39, name: "Premier League", country: "England", logo: nil, flag: nil, season: 2024, round: "Regular Season - 10"),
            teams: Teams(
                home: TeamInfo(id: 42, name: "Arsenal", logo: "https://media.api-sports.io/football/teams/42.png", winner: nil),
                away: TeamInfo(id: 49, name: "Chelsea", logo: "https://media.api-sports.io/football/teams/49.png", winner: nil)
            ),
            goals: Goals(home: 1, away: 0),
            score: Score(
                halftime: Goals(home: 0, away: 0),
                fulltime: Goals(home: 1, away: 0),
                extratime: Goals(home: nil, away: nil),
                penalty: Goals(home: nil, away: nil)
            )
        ),
        targetFriendNames: ["James", "Noah"]
    )
}
