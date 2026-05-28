//
//  DualCameraManager.swift
//  Banter
//
//  Manages simultaneous dual-camera capture using AVCaptureMultiCamSession
//  Creates composite images with rear camera as main and front camera as PIP overlay
//

import AVFoundation
import SwiftUI
import Combine

/// Manages simultaneous capture from front and back cameras
class DualCameraManager: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var compositeImage: UIImage?
    @Published var frontImage: UIImage?
    @Published var backImage: UIImage?
    @Published var isCapturing = false
    @Published var retakeCount: Int = 0
    @Published var error: String?
    @Published var isSessionRunning = false
    @Published var previewLayersReady = false
    
    // MARK: - Session State Management
    
    private enum SessionState {
        case notStarted
        case configuring
        case running
        case paused
    }
    
    private var sessionState: SessionState = .notStarted
    
    // MARK: - Private Properties
    
    private var multiCamSession: AVCaptureMultiCamSession?
    private var frontPhotoOutput: AVCapturePhotoOutput?
    private var backPhotoOutput: AVCapturePhotoOutput?
    private var frontCaptureDelegate: DualPhotoCaptureDelegate?
    private var backCaptureDelegate: DualPhotoCaptureDelegate?
    
    // Cache preview layers to avoid recreating them
    private var cachedFrontPreviewLayer: AVCaptureVideoPreviewLayer?
    private var cachedBackPreviewLayer: AVCaptureVideoPreviewLayer?
    
    // Synchronization for simultaneous capture
    private var capturedFrontImage: UIImage?
    private var capturedBackImage: UIImage?
    private var captureCompletion: ((UIImage?, UIImage?, UIImage?) -> Void)?
    private let captureLock = NSLock()
    
    // MARK: - Initialization
    
    override init() {
        super.init()
    }
    
    // MARK: - Device Support
    
    /// Check if device supports multi-camera capture
    func supportsMultiCam() -> Bool {
        return AVCaptureMultiCamSession.isMultiCamSupported
    }
    
    // MARK: - Session Management
    
    /// Start the multi-camera session
    func startSession() {
        // Check camera permission first
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        guard status == .authorized else {
            DispatchQueue.main.async { self.error = "Camera access not authorized" }
            print("❌ Camera permission not granted: \(status.rawValue)")
            return
        }
        
        guard supportsMultiCam() else {
            DispatchQueue.main.async { self.error = "Device does not support multi-camera capture" }
            print("❌ Multi-camera not supported on this device")
            return
        }
        
        // If session is already running or paused, resume it
        if sessionState == .running {
            print("✅ Camera session already running - reusing existing session")
            DispatchQueue.main.async {
                self.isSessionRunning = true
            }
            return
        }
        
        if sessionState == .paused, let session = multiCamSession {
            print("▶️ Resuming paused camera session")
            sessionState = .running
            DispatchQueue.global(qos: .userInitiated).async {
                session.startRunning()
                DispatchQueue.main.async {
                    self.isSessionRunning = true
                    print("✅ Camera session resumed")
                }
            }
            return
        }
        
        // Create new session
        sessionState = .configuring
        multiCamSession = AVCaptureMultiCamSession()
        
        guard let session = multiCamSession else {
            DispatchQueue.main.async { self.error = "Failed to create multi-camera session" }
            return
        }
        
        session.beginConfiguration()
        
        // Setup front camera
        guard let frontCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            DispatchQueue.main.async { self.error = "Front camera not available" }
            session.commitConfiguration()
            return
        }
        
        // Setup back camera
        guard let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            DispatchQueue.main.async { self.error = "Back camera not available" }
            session.commitConfiguration()
            return
        }
        
        do {
            // Add front camera input
            let frontInput = try AVCaptureDeviceInput(device: frontCamera)
            if session.canAddInput(frontInput) {
                session.addInputWithNoConnections(frontInput)
                
                // Setup front photo output
                let frontOutput = AVCapturePhotoOutput()
                if session.canAddOutput(frontOutput) {
                    session.addOutputWithNoConnections(frontOutput)
                    
                    // Create connection
                    guard let frontVideoPort = frontInput.ports(for: .video, sourceDeviceType: frontCamera.deviceType, sourceDevicePosition: .front).first else {
                        throw NSError(domain: "DualCameraManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "No front video port"])
                    }
                    
                    let frontConnection = AVCaptureConnection(inputPorts: [frontVideoPort], output: frontOutput)
                    if session.canAddConnection(frontConnection) {
                        session.addConnection(frontConnection)
                    }
                    
                    frontPhotoOutput = frontOutput
                    print("✅ Front camera configured")
                }
            }
            
            // Add back camera input
            let backInput = try AVCaptureDeviceInput(device: backCamera)
            if session.canAddInput(backInput) {
                session.addInputWithNoConnections(backInput)
                
                // Setup back photo output
                let backOutput = AVCapturePhotoOutput()
                if session.canAddOutput(backOutput) {
                    session.addOutputWithNoConnections(backOutput)
                    
                    // Create connection
                    guard let backVideoPort = backInput.ports(for: .video, sourceDeviceType: backCamera.deviceType, sourceDevicePosition: .back).first else {
                        throw NSError(domain: "DualCameraManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "No back video port"])
                    }
                    
                    let backConnection = AVCaptureConnection(inputPorts: [backVideoPort], output: backOutput)
                    if session.canAddConnection(backConnection) {
                        session.addConnection(backConnection)
                    }
                    
                    backPhotoOutput = backOutput
                    print("✅ Back camera configured")
                }
            }
            
            session.commitConfiguration()
            
            // Start session on background thread
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                session.startRunning()
                DispatchQueue.main.async {
                    self?.sessionState = .running
                    self?.isSessionRunning = true
                    print("✅ Multi-camera session started and ready for reuse")
                }
            }
            
        } catch {
            self.error = "Failed to setup cameras: \(error.localizedDescription)"
            print("❌ Camera setup failed: \(error)")
            session.commitConfiguration()
        }
    }
    
    /// Pause the multi-camera session (keep session alive for quick resume)
    func pauseSession() {
        guard let session = multiCamSession, sessionState == .running else {
            return
        }
        
        sessionState = .paused
        isSessionRunning = false
        previewLayersReady = false
        
        DispatchQueue.global(qos: .userInitiated).async {
            session.stopRunning()
            print("⏸️ Multi-camera session paused (can be quickly resumed)")
        }
    }
    
    /// Stop the multi-camera session completely
    func stopSession() {
        guard let session = multiCamSession else {
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            session.stopRunning()
        }
        
        multiCamSession = nil
        sessionState = .notStarted
        isSessionRunning = false
        
        // Clear cached preview layers
        cachedFrontPreviewLayer = nil
        cachedBackPreviewLayer = nil
        
        print("🛑 Multi-camera session stopped completely")
    }
    
    // MARK: - Simultaneous Capture
    
    /// Capture from both cameras simultaneously
    func captureSimultaneous(completion: @escaping (UIImage?, UIImage?, UIImage?) -> Void) {
        guard isSessionRunning else {
            print("❌ Session not running")
            completion(nil, nil, nil)
            return
        }
        
        guard let frontOutput = frontPhotoOutput,
              let backOutput = backPhotoOutput else {
            print("❌ Photo outputs not ready")
            completion(nil, nil, nil)
            return
        }
        
        isCapturing = true
        captureCompletion = completion
        capturedFrontImage = nil
        capturedBackImage = nil
        
        let settings = AVCapturePhotoSettings()
        
        // Capture front camera
        frontCaptureDelegate = DualPhotoCaptureDelegate { [weak self] image in
            self?.handleFrontCapture(image)
        }
        
        // Capture back camera
        backCaptureDelegate = DualPhotoCaptureDelegate { [weak self] image in
            self?.handleBackCapture(image)
        }
        
        print("📸 Capturing from both cameras...")
        
        // Capture both simultaneously
        frontOutput.capturePhoto(with: settings, delegate: frontCaptureDelegate!)
        backOutput.capturePhoto(with: settings, delegate: backCaptureDelegate!)
    }
    
    // MARK: - Capture Handling
    
    private func handleFrontCapture(_ image: UIImage?) {
        captureLock.lock()
        defer { captureLock.unlock() }
        
        capturedFrontImage = image
        print(image != nil ? "✅ Front camera captured" : "❌ Front camera failed")
        
        checkCaptureComplete()
    }
    
    private func handleBackCapture(_ image: UIImage?) {
        captureLock.lock()
        defer { captureLock.unlock() }
        
        capturedBackImage = image
        print(image != nil ? "✅ Back camera captured" : "❌ Back camera failed")
        
        checkCaptureComplete()
    }
    
    private func checkCaptureComplete() {
        // Check if both captures are complete
        guard capturedFrontImage != nil && capturedBackImage != nil else {
            return
        }
        
        print("🎨 Creating composite image...")
        
        // Create composite image
        let composite = compositeImages(back: capturedBackImage!, front: capturedFrontImage!)
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            
            self.frontImage = self.capturedFrontImage
            self.backImage = self.capturedBackImage
            self.compositeImage = composite
            self.isCapturing = false
            
            print(composite != nil ? "✅ Composite image created" : "❌ Composite creation failed")
            
            // Call completion handler
            self.captureCompletion?(composite, self.capturedFrontImage, self.capturedBackImage)
            
            // Clear capture state
            self.captureCompletion = nil
            self.frontCaptureDelegate = nil
            self.backCaptureDelegate = nil
        }
    }
    
    // MARK: - Image Compositing
    
    /// Composite images: back (main) + front (PIP, rounded rectangle)
    private func compositeImages(back: UIImage, front: UIImage) -> UIImage? {
        // Main image size (back camera)
        let mainSize = back.size
        
        // PIP size: 25% of main width, maintaining aspect ratio
        let pipWidth = mainSize.width * 0.25
        let pipHeight = pipWidth * (front.size.height / front.size.width)
        
        // PIP position: top-right corner, 20pt from edges, 60pt from top
        let pipX = mainSize.width - pipWidth - 20
        let pipY: CGFloat = 60
        let pipRect = CGRect(x: pipX, y: pipY, width: pipWidth, height: pipHeight)
        
        // Create composite image
        UIGraphicsBeginImageContextWithOptions(mainSize, false, back.scale)
        defer { UIGraphicsEndImageContext() }
        
        guard let context = UIGraphicsGetCurrentContext() else {
            print("❌ Failed to get graphics context")
            return nil
        }
        
        // Draw main image (back camera)
        back.draw(at: .zero)
        
        // Draw PIP with rounded corners and border
        let borderWidth: CGFloat = 3
        let cornerRadius: CGFloat = 12
        
        // Create rounded rect path
        let pipPath = UIBezierPath(roundedRect: pipRect, cornerRadius: cornerRadius)
        
        // Clip to rounded rect
        context.saveGState()
        pipPath.addClip()
        
        // Draw front camera image
        front.draw(in: pipRect)
        
        context.restoreGState()
        
        // Draw white border
        context.setStrokeColor(UIColor.white.cgColor)
        context.setLineWidth(borderWidth)
        pipPath.stroke()
        
        // Get composite image
        let compositeImage = UIGraphicsGetImageFromCurrentImageContext()
        
        return compositeImage
    }
    
    // MARK: - Preview Layers
    
    /// Get preview layer for front camera (with proper multi-cam connection)
    func getFrontPreviewLayer() -> AVCaptureVideoPreviewLayer? {
        // Return cached layer if available
        if let cached = cachedFrontPreviewLayer {
            return cached
        }
        
        guard let session = multiCamSession else { return nil }
        
        // For multi-cam, we need to use sessionWithNoConnection and create manual connection
        let previewLayer = AVCaptureVideoPreviewLayer(sessionWithNoConnection: session)
        previewLayer.videoGravity = .resizeAspectFill
        
        // Find front camera input
        guard let frontInput = session.inputs.first(where: { input in
            guard let deviceInput = input as? AVCaptureDeviceInput else { return false }
            return deviceInput.device.position == .front
        }) as? AVCaptureDeviceInput else {
            print("⚠️ No front camera input found for preview")
            return nil
        }
        
        // Get video port
        guard let videoPort = frontInput.ports(for: .video, sourceDeviceType: frontInput.device.deviceType, sourceDevicePosition: .front).first else {
            print("⚠️ No front video port for preview")
            return nil
        }
        
        // Create connection for preview layer
        let connection = AVCaptureConnection(inputPort: videoPort, videoPreviewLayer: previewLayer)
        if session.canAddConnection(connection) {
            session.addConnection(connection)
            print("✅ Front camera preview layer connected")
            
            // Cache the layer
            cachedFrontPreviewLayer = previewLayer
        } else {
            print("⚠️ Cannot add front preview connection")
        }
        
        return previewLayer
    }
    
    /// Get preview layer for back camera (with proper multi-cam connection)
    func getBackPreviewLayer() -> AVCaptureVideoPreviewLayer? {
        // Return cached layer if available
        if let cached = cachedBackPreviewLayer {
            return cached
        }
        
        guard let session = multiCamSession else { return nil }
        
        // For multi-cam, we need to use sessionWithNoConnection and create manual connection
        let previewLayer = AVCaptureVideoPreviewLayer(sessionWithNoConnection: session)
        previewLayer.videoGravity = .resizeAspectFill
        
        // Find back camera input
        guard let backInput = session.inputs.first(where: { input in
            guard let deviceInput = input as? AVCaptureDeviceInput else { return false }
            return deviceInput.device.position == .back
        }) as? AVCaptureDeviceInput else {
            print("⚠️ No back camera input found for preview")
            return nil
        }
        
        // Get video port
        guard let videoPort = backInput.ports(for: .video, sourceDeviceType: backInput.device.deviceType, sourceDevicePosition: .back).first else {
            print("⚠️ No back video port for preview")
            return nil
        }
        
        // Create connection for preview layer
        let connection = AVCaptureConnection(inputPort: videoPort, videoPreviewLayer: previewLayer)
        if session.canAddConnection(connection) {
            session.addConnection(connection)
            print("✅ Back camera preview layer connected")
            
            // Cache the layer
            cachedBackPreviewLayer = previewLayer
        } else {
            print("⚠️ Cannot add back preview connection")
        }
        
        return previewLayer
    }
    
    // MARK: - Retake Management
    
    /// Increment retake counter
    func incrementRetakeCount() {
        retakeCount += 1
        print("🔄 Retake count: \(retakeCount)/3")
    }
    
    /// Reset for new capture session
    func reset() {
        retakeCount = 0
        compositeImage = nil
        frontImage = nil
        backImage = nil
        capturedFrontImage = nil
        capturedBackImage = nil
        print("🔄 Camera manager reset")
    }
}

// MARK: - Dual Photo Capture Delegate

class DualPhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (UIImage?) -> Void
    
    init(completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
        super.init()
    }
    
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error = error {
            print("❌ Photo capture error: \(error)")
            completion(nil)
            return
        }
        
        guard let imageData = photo.fileDataRepresentation(),
              let image = UIImage(data: imageData) else {
            print("❌ Failed to get image data")
            completion(nil)
            return
        }
        
        completion(image)
    }
}

// MARK: - Dual Camera Preview

struct DualCameraPreview: UIViewRepresentable {
    @ObservedObject var cameraManager: DualCameraManager
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .black
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Always log the current state for debugging
        
        // Only proceed if bounds are valid (non-zero)
        guard uiView.bounds.width > 0 && uiView.bounds.height > 0 else {
            return
        }
        
        // Check if layers already exist
        let hasPreviewLayers = uiView.layer.sublayers?.contains(where: { $0 is AVCaptureVideoPreviewLayer }) ?? false
        
        if cameraManager.isSessionRunning {
            if !hasPreviewLayers {
                setupPreviewLayers(in: uiView)
                // Mark preview as ready after adding layers
                DispatchQueue.main.async {
                    self.cameraManager.previewLayersReady = true
                    print("✅ Preview layers ready for display")
                }
            } else {
                // Just update frames for existing layers
                updatePreviewFrames(in: uiView)
            }
        } else {
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    class Coordinator {
        // Empty for now, available for future use
}
    
    private func setupPreviewLayers(in view: UIView) {
        // Remove any existing preview layers first
        view.layer.sublayers?.forEach { layer in
            if layer is AVCaptureVideoPreviewLayer {
                layer.removeFromSuperlayer()
            }
        }
        
        // Add back camera preview (full screen)
        if let backPreview = cameraManager.getBackPreviewLayer() {
            backPreview.frame = view.bounds
            backPreview.videoGravity = .resizeAspectFill
            view.layer.insertSublayer(backPreview, at: 0)
        }
        
        // Add front camera preview (PIP in top-right)
        if let frontPreview = cameraManager.getFrontPreviewLayer() {
            let pipWidth = view.bounds.width * 0.25
            let pipHeight = pipWidth * (4.0 / 3.0) // Assume 4:3 aspect ratio
            let pipX = view.bounds.width - pipWidth - 20
            let pipY: CGFloat = 60
            
            frontPreview.frame = CGRect(x: pipX, y: pipY, width: pipWidth, height: pipHeight)
            frontPreview.cornerRadius = 12
            frontPreview.borderWidth = 3
            frontPreview.borderColor = UIColor.white.cgColor
            frontPreview.videoGravity = .resizeAspectFill
            
            view.layer.insertSublayer(frontPreview, at: 1)
        }
    }
    
    private func updatePreviewFrames(in view: UIView) {
        // Update frames for existing preview layers
        guard let sublayers = view.layer.sublayers else { return }
        
        for (index, layer) in sublayers.enumerated() {
            guard let previewLayer = layer as? AVCaptureVideoPreviewLayer else { continue }
            
            if index == 0 {
                // Back camera (full screen)
                previewLayer.frame = view.bounds
            } else {
                // Front camera (PIP)
                let pipWidth = view.bounds.width * 0.25
                let pipHeight = pipWidth * (4.0 / 3.0)
                let pipX = view.bounds.width - pipWidth - 20
                let pipY: CGFloat = 60
                previewLayer.frame = CGRect(x: pipX, y: pipY, width: pipWidth, height: pipHeight)
            }
            }
        }
    }

