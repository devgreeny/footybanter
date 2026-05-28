//
//  CloudKitManager.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import CloudKit

enum CloudKitError: Error {
    case notAuthenticated
    case recordNotFound
    case saveFailed(Error)
    case fetchFailed(Error)
    case deleteFailed(Error)
    
    var localizedDescription: String {
        switch self {
        case .notAuthenticated:
            return "User is not signed in to iCloud"
        case .recordNotFound:
            return "User profile not found"
        case .saveFailed(let error):
            return "Failed to save: \(error.localizedDescription)"
        case .fetchFailed(let error):
            return "Failed to fetch: \(error.localizedDescription)"
        case .deleteFailed(let error):
            return "Failed to delete: \(error.localizedDescription)"
        }
    }
}

class CloudKitManager {
    static let shared = CloudKitManager()
    
    private let container: CKContainer
    private let database: CKDatabase
    
    private init() {
        self.container = CKContainer.default()
        self.database = container.privateCloudDatabase
    }
    
    // MARK: - Authentication
    
    func checkUserAuthentication() async -> Bool {
        do {
            let status = try await container.accountStatus()
            print("☁️ CloudKit Account Status: \(status.rawValue)")
            return status == .available
        } catch {
            print("❌ CloudKit auth check failed: \(error)")
            return false
        }
    }
    
    func getUserRecordID() async throws -> CKRecord.ID {
        return try await container.userRecordID()
    }
    
    // MARK: - User Profile CRUD
    
    func fetchUserProfile() async throws -> UserProfile? {
        print("☁️ Fetching user profile from CloudKit...")
        
        do {
            let userRecordID = try await getUserRecordID()
            let profileRecordID = CKRecord.ID(recordName: "profile_\(userRecordID.recordName)")
            
            let record = try await database.record(for: profileRecordID)
            
            guard let profile = UserProfile(from: record) else {
                print("❌ Failed to parse user profile from record")
                return nil
            }
            
            print("✅ User profile fetched: \(profile.username) - \(profile.primaryTeamName)")
            return profile
            
        } catch let error as CKError where error.code == .unknownItem {
            print("📭 No user profile found (new user)")
            return nil
        } catch {
            print("❌ Error fetching user profile: \(error)")
            throw CloudKitError.fetchFailed(error)
        }
    }
    
    func createUserProfile(username: String, team: PremierLeagueTeam) async throws -> UserProfile {
        print("☁️ Creating new user profile...")
        
        let userRecordID = try await getUserRecordID()
        let profileID = "profile_\(userRecordID.recordName)"
        
        let profile = UserProfile(
            id: profileID,
            username: username,
            primaryTeamId: team.id,
            primaryTeamName: team.name,
            customRivals: []
        )
        
        try await saveUserProfile(profile)
        print("✅ User profile created: \(username) - \(team.name)")
        
        return profile
    }
    
    func saveUserProfile(_ profile: UserProfile) async throws {
        print("☁️ Saving user profile to CloudKit...")
        
        var updatedProfile = profile
        updatedProfile.updatedAt = Date()
        
        let record = updatedProfile.toCKRecord()
        
        do {
            _ = try await database.save(record)
            print("✅ User profile saved successfully")
        } catch {
            print("❌ Error saving user profile: \(error)")
            throw CloudKitError.saveFailed(error)
        }
    }
    
    func updatePrimaryTeam(teamId: Int, teamName: String) async throws {
        guard var profile = try await fetchUserProfile() else {
            throw CloudKitError.recordNotFound
        }
        
        profile.primaryTeamId = teamId
        profile.primaryTeamName = teamName
        
        try await saveUserProfile(profile)
        print("✅ Primary team updated to: \(teamName)")
    }
    
    func updateCustomRivals(_ rivals: [String]) async throws {
        guard var profile = try await fetchUserProfile() else {
            throw CloudKitError.recordNotFound
        }
        
        profile.customRivals = rivals
        try await saveUserProfile(profile)
        print("✅ Custom rivals updated: \(rivals)")
    }
    
    func deleteUserProfile() async throws {
        print("☁️ Deleting user profile...")
        
        do {
            let userRecordID = try await getUserRecordID()
            let profileRecordID = CKRecord.ID(recordName: "profile_\(userRecordID.recordName)")
            
            _ = try await database.deleteRecord(withID: profileRecordID)
            print("✅ User profile deleted")
        } catch {
            print("❌ Error deleting user profile: \(error)")
            throw CloudKitError.deleteFailed(error)
        }
    }
}

