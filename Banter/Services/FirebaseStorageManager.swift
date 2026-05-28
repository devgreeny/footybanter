//
//  FirebaseStorageManager.swift
//  Banter
//
//  Handles photo uploads/downloads to Firebase Storage
//

import Foundation
import FirebaseStorage
import UIKit

class FirebaseStorageManager {
    static let shared = FirebaseStorageManager()
    
    private let storage: Storage
    private let storageRef: StorageReference
    
    private init() {
        self.storage = Storage.storage()
        self.storageRef = storage.reference()
    }
    
    // MARK: - Photo Upload
    
    /// Upload a photo pair (front and back) for a moment
    func uploadMomentPhotos(userId: String, momentId: String, frontPhoto: UIImage, backPhoto: UIImage) async throws -> (frontUrl: String, backUrl: String) {
        print("📤 Uploading moment photos for moment \(momentId)...")
        
        // Compress images
        guard let frontData = frontPhoto.jpegData(compressionQuality: 0.7),
              let backData = backPhoto.jpegData(compressionQuality: 0.7) else {
            throw FirebaseError.invalidData
        }
        
        // Upload both photos in parallel
        async let frontUpload = uploadPhoto(data: frontData, path: "users/\(userId)/moments/\(momentId)/front.jpg")
        async let backUpload = uploadPhoto(data: backData, path: "users/\(userId)/moments/\(momentId)/back.jpg")
        
        let (frontUrl, backUrl) = try await (frontUpload, backUpload)
        
        print("✅ Photos uploaded successfully")
        return (frontUrl, backUrl)
    }
    
    /// Upload a single photo
    private func uploadPhoto(data: Data, path: String) async throws -> String {
        let photoRef = storageRef.child(path)
        
        // Set metadata
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        
        do {
            // Upload data
            _ = try await photoRef.putDataAsync(data, metadata: metadata)
            
            // Get download URL
            let downloadURL = try await photoRef.downloadURL()
            
            print("✅ Photo uploaded to \(path)")
            return downloadURL.absoluteString
        } catch {
            print("❌ Failed to upload photo to \(path): \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Upload a single photo (public method for BanterManager)
    func uploadPhoto(_ data: Data, userId: String, momentId: String, photoType: String) async throws -> String {
        let path = "users/\(userId)/moments/\(momentId)/\(photoType).jpg"
        return try await uploadPhoto(data: data, path: path)
    }
    
    /// Upload composite image with original front and back photos
    func uploadCompositeWithOriginals(
        composite: Data,
        front: Data,
        back: Data,
        userId: String,
        momentId: String
    ) async throws -> (compositeUrl: String, frontUrl: String, backUrl: String) {
        print("📤 Uploading composite with originals for moment \(momentId)...")
        
        // Upload all three images in parallel
        async let compositeUpload = uploadPhoto(data: composite, path: "users/\(userId)/moments/\(momentId)/composite.jpg")
        async let frontUpload = uploadPhoto(data: front, path: "users/\(userId)/moments/\(momentId)/front.jpg")
        async let backUpload = uploadPhoto(data: back, path: "users/\(userId)/moments/\(momentId)/back.jpg")
        
        let (compositeUrl, frontUrl, backUrl) = try await (compositeUpload, frontUpload, backUpload)
        
        print("✅ Composite with originals uploaded successfully")
        return (compositeUrl, frontUrl, backUrl)
    }
    
    // MARK: - Video Upload
    
    /// Upload a video for a banter moment
    func uploadVideo(_ data: Data, userId: String, momentId: String) async throws -> String {
        print("📤 Uploading video for moment \(momentId)...")
        
        let path = "users/\(userId)/moments/\(momentId)/video.mp4"
        let videoRef = storageRef.child(path)
        
        // Set metadata
        let metadata = StorageMetadata()
        metadata.contentType = "video/mp4"
        
        do {
            // Upload data
            _ = try await videoRef.putDataAsync(data, metadata: metadata)
            
            // Get download URL
            let downloadURL = try await videoRef.downloadURL()
            
            print("✅ Video uploaded to \(path)")
            return downloadURL.absoluteString
        } catch {
            print("❌ Failed to upload video to \(path): \(error)")
            throw FirebaseError.saveFailed(error.localizedDescription)
        }
    }
    
    /// Download a video from URL
    func downloadVideo(from urlString: String) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw FirebaseError.invalidData
        }
        
        
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            print("✅ Video downloaded (\(data.count) bytes)")
            return data
        } catch {
            print("❌ Failed to download video: \(error)")
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Photo Download
    
    /// Download a photo from URL
    func downloadPhoto(from urlString: String) async throws -> UIImage {
        guard let url = URL(string: urlString) else {
            throw FirebaseError.invalidData
        }
        
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            
            guard let image = UIImage(data: data) else {
                throw FirebaseError.invalidData
            }
            
            return image
        } catch {
            throw FirebaseError.fetchFailed(error.localizedDescription)
        }
    }
    
    // MARK: - Photo Deletion
    
    /// Delete a file at a specific URL
    func deleteFile(at urlString: String) async throws {
        // Extract the storage path from the URL
        guard let url = URL(string: urlString),
              let pathRange = urlString.range(of: "/o/"),
              let endRange = urlString.range(of: "?alt=") else {
            return // Invalid URL format, skip deletion
        }
        
        // Extract the path between /o/ and ?alt=
        let encodedPath = String(urlString[pathRange.upperBound..<endRange.lowerBound])
        guard let path = encodedPath.removingPercentEncoding else {
            return
        }
        
        let fileRef = storageRef.child(path)
        
        do {
            try await fileRef.delete()
        } catch {
            // File may not exist, ignore error
        }
    }
    
    /// Delete moment photos
    func deleteMomentPhotos(userId: String, momentId: String) async throws {
        print("🗑️ Deleting photos for moment \(momentId)...")
        
        let frontRef = storageRef.child("users/\(userId)/moments/\(momentId)/front.jpg")
        let backRef = storageRef.child("users/\(userId)/moments/\(momentId)/back.jpg")
        
        do {
            // Delete both photos
            try await frontRef.delete()
            try await backRef.delete()
            
            print("✅ Photos deleted")
        } catch {
            print("⚠️ Error deleting photos (may not exist): \(error)")
            // Don't throw - photos might already be deleted
        }
    }
    
    /// Delete all photos for a user (cleanup)
    func deleteAllUserPhotos(userId: String) async throws {
        print("🗑️ Deleting all photos for user \(userId)...")
        
        let userRef = storageRef.child("users/\(userId)")
        
        do {
            // List all items
            let result = try await userRef.listAll()
            
            // Delete all files
            for item in result.items {
                try await item.delete()
            }
            
            // Recursively delete all subdirectories
            for prefix in result.prefixes {
                try await deleteDirectory(prefix)
            }
            
            print("✅ All user photos deleted")
        } catch {
            print("❌ Failed to delete user photos: \(error)")
            throw FirebaseError.deleteFailed(error.localizedDescription)
        }
    }
    
    /// Helper to recursively delete a directory
    private func deleteDirectory(_ ref: StorageReference) async throws {
        let result = try await ref.listAll()
        
        // Delete all files
        for item in result.items {
            try await item.delete()
        }
        
        // Recursively delete subdirectories
        for prefix in result.prefixes {
            try await deleteDirectory(prefix)
        }
    }
}


