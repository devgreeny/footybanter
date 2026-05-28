//
//  CameraManager.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import AVFoundation
import SwiftUI
import Combine

/// Manages camera capture for Banter moments
class CameraManager: NSObject, ObservableObject {
    
    // MARK: - Published Properties
    
    @Published var isCameraAuthorized = false
    @Published var capturedFrontPhoto: UIImage?
    @Published var capturedBackPhoto: UIImage?
    @Published var isCapturing = false
    @Published var error: String?
    @Published var isSessionRunning = false
    @Published var previewLayersReady = false
    
    // MARK: - Private Properties
    
    var captureSession: AVCaptureSession? // Changed to internal for CameraView access
    private var frontCameraInput: AVCaptureDeviceInput?
    private var backCameraInput: AVCaptureDeviceInput?
    private var photoOutput: AVCapturePhotoOutput?
    private var currentCameraPosition: AVCaptureDevice.Position = .front // Start with front camera for selfies
    private var photoCaptureDelegate: PhotoCaptureDelegate? // Keep strong reference
    
    // For sequential capture on Mac
    private var isCapturingFront = false
    private var isCapturingBack = false
    
    // MARK: - Initialization
    
    override init() {
        super.init()
        checkCameraAuthorization()
    }
    
    // MARK: - Authorization
    
    func checkCameraAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isCameraAuthorized = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.isCameraAuthorized = granted
                }
            }
        default:
            isCameraAuthorized = false
        }
    }
    
    // MARK: - Session Management
    
    func startSession() {
        guard isCameraAuthorized else {
            error = "Camera access not authorized"
            return
        }
        
        captureSession = AVCaptureSession()
        captureSession?.sessionPreset = .photo
        
        setupCamera(position: .front) // Start with front camera for selfies
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.captureSession?.startRunning()
            
            // Notify that session is running (triggers preview update)
            DispatchQueue.main.async {
                self?.isSessionRunning = true
                print("✅ Camera session is now running (front camera)")
            }
        }
    }
    
    func stopSession() {
        captureSession?.stopRunning()
        captureSession = nil
        isSessionRunning = false
        previewLayersReady = false
        print("🛑 Camera session stopped")
    }
    
    private func setupCamera(position: AVCaptureDevice.Position) {
        guard let captureSession = captureSession else { return }
        
        // Remove existing inputs
        captureSession.inputs.forEach { captureSession.removeInput($0) }
        
        // Get camera device
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            error = "Camera not available"
            return
        }
        
        // Create input
        do {
            let input = try AVCaptureDeviceInput(device: camera)
            if captureSession.canAddInput(input) {
                captureSession.addInput(input)
                currentCameraPosition = position
            }
        } catch {
            self.error = "Failed to setup camera: \(error.localizedDescription)"
        }
        
        // Setup photo output
        if photoOutput == nil {
            photoOutput = AVCapturePhotoOutput()
            if let photoOutput = photoOutput, captureSession.canAddOutput(photoOutput) {
                captureSession.addOutput(photoOutput)
            }
        }
    }
    
    // MARK: - Camera Switching
    
    func switchCamera() {
        let newPosition: AVCaptureDevice.Position = currentCameraPosition == .back ? .front : .back
        setupCamera(position: newPosition)
        print("📷 Switched to \(newPosition == .front ? "front" : "back") camera")
    }
    
    func getCurrentCameraPosition() -> AVCaptureDevice.Position {
        return currentCameraPosition
    }
    
    // MARK: - Photo Capture
    
    /// Capture a photo from the current camera position
    func capturePhoto(completion: @escaping (UIImage?) -> Void) {
        performCapture(completion: completion)
    }
    
    /// Capture both front and back photos
    /// On Mac: captures sequentially (back, then front)
    /// On iPhone: captures simultaneously (future enhancement)
    func captureBothPhotos(completion: @escaping (UIImage?, UIImage?) -> Void) {
        isCapturing = true
        capturedFrontPhoto = nil
        capturedBackPhoto = nil
        
        #if targetEnvironment(macCatalyst) || os(macOS)
        // Mac: Sequential capture
        print("📸 Mac: Capturing back photo first...")
        capturePhoto(position: .back) { [weak self] backImage in
            guard let self = self else { return }
            self.capturedBackPhoto = backImage
            
            print("📸 Mac: Switching to front camera...")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.capturePhoto(position: .front) { frontImage in
                    self.capturedFrontPhoto = frontImage
                    self.isCapturing = false
                    
                    print("✅ Mac: Captured both photos")
                    completion(frontImage, backImage)
                }
            }
        }
        #else
        // iPhone: Sequential capture with 1 second delay
        print("📸 iPhone: Capturing back photo first...")
        capturePhoto(position: .back) { [weak self] backImage in
            guard let self = self else { return }
            self.capturedBackPhoto = backImage
            print("✅ Back photo captured, waiting 1 second...")
            
            // 1 SECOND DELAY - gives user time to adjust for front camera
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                print("📸 iPhone: Capturing front photo...")
                self.capturePhoto(position: .front) { frontImage in
                    self.capturedFrontPhoto = frontImage
                    self.isCapturing = false
                    print("✅ iPhone: Both photos captured")
                    completion(frontImage, backImage)
                }
            }
        }
        #endif
    }
    
    private func capturePhoto(position: AVCaptureDevice.Position, completion: @escaping (UIImage?) -> Void) {
        // Switch to the correct camera
        if currentCameraPosition != position {
            setupCamera(position: position)
            // Give camera a moment to adjust
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                self?.performCapture(completion: completion)
            }
        } else {
            performCapture(completion: completion)
        }
    }
    
    private func performCapture(completion: @escaping (UIImage?) -> Void) {
        guard let photoOutput = photoOutput else {
            print("❌ No photo output available")
            completion(nil)
            return
        }
        
        print("📸 Starting photo capture...")
        let settings = AVCapturePhotoSettings()
        
        // Store delegate as property to keep it alive during capture
        photoCaptureDelegate = PhotoCaptureDelegate(completion: { [weak self] image in
            print(image != nil ? "✅ Photo captured successfully" : "❌ Photo capture returned nil")
            completion(image)
            self?.photoCaptureDelegate = nil // Clear after completion
        })
        
        photoOutput.capturePhoto(with: settings, delegate: photoCaptureDelegate!)
    }
    
    // MARK: - Preview Layer
    
    func getPreviewLayer() -> AVCaptureVideoPreviewLayer? {
        guard let captureSession = captureSession else { return nil }
        let previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        previewLayer.videoGravity = .resizeAspectFill
        return previewLayer
    }
}

// MARK: - Photo Capture Delegate

class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (UIImage?) -> Void
    
    init(completion: @escaping (UIImage?) -> Void) {
        self.completion = completion
        super.init()
        print("📷 PhotoCaptureDelegate initialized")
    }
    
    deinit {
        print("📷 PhotoCaptureDelegate deallocated")
    }
    
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        print("📷 Photo capture delegate callback received")
        
        if let error = error {
            print("❌ Photo capture error: \(error)")
            completion(nil)
            return
        }
        
        guard let imageData = photo.fileDataRepresentation(),
              let image = UIImage(data: imageData) else {
            print("❌ Failed to get image data from photo")
            completion(nil)
            return
        }
        
        print("✅ Photo data converted to UIImage successfully")
        completion(image)
    }
}

// MARK: - Camera Preview UIViewRepresentable

struct CameraPreview: UIViewRepresentable {
    @ObservedObject var cameraManager: CameraManager
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .black
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Only proceed if bounds are valid (non-zero)
        guard uiView.bounds.width > 0 && uiView.bounds.height > 0 else {
            return
        }
        
        // Remove old preview layers
        uiView.layer.sublayers?.forEach { layer in
            if layer is AVCaptureVideoPreviewLayer {
                layer.removeFromSuperlayer()
            }
        }
        
        // Add new preview layer if camera is running
        if cameraManager.isSessionRunning, let previewLayer = cameraManager.getPreviewLayer() {
            previewLayer.frame = uiView.bounds
            previewLayer.videoGravity = .resizeAspectFill
            uiView.layer.insertSublayer(previewLayer, at: 0)
            DispatchQueue.main.async {
                self.cameraManager.previewLayersReady = true
                print("✅ Preview layers ready for display")
            }
        } else if !cameraManager.isSessionRunning {
            print("⚠️ Camera session not running yet")
        } else {
            print("⚠️ No preview layer available yet")
        }
    }
}

