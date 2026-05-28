//
//  ProfilePictureService.swift
//  Banter
//
//  Service for uploading/downloading/deleting profile pictures from Firebase Storage
//

import Foundation
import UIKit
import FirebaseStorage

enum ProfilePictureError: Error {
    case compressionFailed
    case uploadFailed(String)
    case downloadFailed(String)
    case deletionFailed(String)
    case invalidURL
    
    var localizedDescription: String {
        switch self {
        case .compressionFailed:
            return "Failed to compress image"
        case .uploadFailed(let message):
            return "Failed to upload: \(message)"
        case .downloadFailed(let message):
            return "Failed to download: \(message)"
        case .deletionFailed(let message):
            return "Failed to delete: \(message)"
        case .invalidURL:
            return "Invalid image URL"
        }
    }
}

class ProfilePictureService {
    static let shared = ProfilePictureService()
    
    private let storage: Storage
    private let maxImageSize: CGFloat = 1024 // Max width/height
    private let compressionQuality: CGFloat = 0.7 // JPEG quality (0.0 - 1.0)
    private let maxFileSizeKB: Int = 500 // Max 500 KB
    
    private init() {
        self.storage = Storage.storage()
    }
    
    // MARK: - Upload
    
    /// Upload profile picture for a user
    /// - Parameters:
    ///   - userId: The user's Firebase UID
    ///   - image: The UIImage to upload
    /// - Returns: The download URL of the uploaded image
    func uploadProfilePicture(userId: String, image: UIImage) async throws -> String {
        print("📸 Uploading profile picture for user \(userId)...")
        
        // Resize and compress image
        guard let resizedImage = resizeImage(image, maxSize: maxImageSize),
              let imageData = resizedImage.jpegData(compressionQuality: compressionQuality) else {
            print("❌ Failed to compress image")
            throw ProfilePictureError.compressionFailed
        }
        
        let fileSizeKB = imageData.count / 1024
        print("   Image size: \(fileSizeKB) KB")
        
        // Check file size
        guard fileSizeKB <= maxFileSizeKB else {
            print("❌ Image too large: \(fileSizeKB) KB (max: \(maxFileSizeKB) KB)")
            throw ProfilePictureError.compressionFailed
        }
        
        // Create storage reference
        let filename = "\(userId).jpg"
        let storageRef = storage.reference().child("profile_pictures").child(filename)
        
        // Set metadata
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        // Upload
        do {
            _ = try await storageRef.putDataAsync(imageData, metadata: metadata)
            print("   ✅ Image uploaded successfully")
            
            // Get download URL
            let downloadURL = try await storageRef.downloadURL()
            let urlString = downloadURL.absoluteString
            
            print("   📎 Download URL: \(urlString.prefix(50))...")
            
            // Update user profile with new URL
            try await EnhancedFirebaseManager.shared.updateProfilePicture(
                userId: userId,
                url: urlString
            )
            
            return urlString
        } catch {
            print("❌ Upload failed: \(error.localizedDescription)")
            throw ProfilePictureError.uploadFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Download
    
    /// Download profile picture from URL
    /// - Parameter url: The download URL string
    /// - Returns: The downloaded UIImage
    func downloadProfilePicture(url: String) async throws -> UIImage {
        
        guard let downloadURL = URL(string: url) else {
            print("❌ Invalid URL")
            throw ProfilePictureError.invalidURL
        }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: downloadURL)
            
            guard let image = UIImage(data: data) else {
                print("❌ Failed to create image from data")
                throw ProfilePictureError.downloadFailed("Invalid image data")
            }
            
            print("✅ Profile picture downloaded")
            return image
        } catch {
            print("❌ Download failed: \(error.localizedDescription)")
            throw ProfilePictureError.downloadFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Delete
    
    /// Delete profile picture for a user
    /// - Parameter userId: The user's Firebase UID
    func deleteProfilePicture(userId: String) async throws {
        print("🗑️ Deleting profile picture for user \(userId)...")
        
        let filename = "\(userId).jpg"
        let storageRef = storage.reference().child("profile_pictures").child(filename)
        
        do {
            try await storageRef.delete()
            print("✅ Profile picture deleted")
            
            // Remove URL from user profile
            try await EnhancedFirebaseManager.shared.updateProfilePicture(
                userId: userId,
                url: "" // Empty string to remove
            )
        } catch {
            print("❌ Deletion failed: \(error.localizedDescription)")
            // Don't throw if file doesn't exist
            if (error as NSError).code == StorageErrorCode.objectNotFound.rawValue {
                print("   (File didn't exist, continuing)")
                return
            }
            throw ProfilePictureError.deletionFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Helper Methods
    
    /// Resize image to fit within maxSize while maintaining aspect ratio
    private func resizeImage(_ image: UIImage, maxSize: CGFloat) -> UIImage? {
        let size = image.size
        let widthRatio = maxSize / size.width
        let heightRatio = maxSize / size.height
        let ratio = min(widthRatio, heightRatio, 1.0) // Don't scale up
        
        let newSize = CGSize(
            width: size.width * ratio,
            height: size.height * ratio
        )
        
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return resizedImage
    }
    
    /// Get profile picture URL for a user (from cache or Firebase)
    func getProfilePictureURL(userId: String) async throws -> String? {
        let profile = try await EnhancedFirebaseManager.shared.fetchUserProfile(userId: userId)
        return profile?.profilePicUrl
    }
}

