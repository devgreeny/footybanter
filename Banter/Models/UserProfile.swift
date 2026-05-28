//
//  UserProfile.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import CloudKit

struct UserProfile: Identifiable, Codable {
    let id: String // CloudKit record ID
    var username: String
    var primaryTeamId: Int
    var primaryTeamName: String
    var customRivals: [String] // User-added hatewatch teams
    var createdAt: Date
    var updatedAt: Date
    
    // Computed property to get the primary team
    var primaryTeam: PremierLeagueTeam? {
        PremierLeagueTeams.allTeams.first { $0.id == primaryTeamId }
    }
    
    // Get all rivals (auto + custom)
    func getAllRivals() -> [String] {
        let rivalManager = RivalManager.shared
        let autoRivals = rivalManager.getRivals(for: primaryTeamName)
        return Array(Set(autoRivals + customRivals)).sorted()
    }
    
    // MARK: - CloudKit Conversion
    
    init(id: String, username: String, primaryTeamId: Int, primaryTeamName: String, customRivals: [String] = [], createdAt: Date = Date(), updatedAt: Date = Date()) {
        self.id = id
        self.username = username
        self.primaryTeamId = primaryTeamId
        self.primaryTeamName = primaryTeamName
        self.customRivals = customRivals
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    init?(from record: CKRecord) {
        guard let username = record["username"] as? String,
              let primaryTeamId = record["primaryTeamId"] as? Int,
              let primaryTeamName = record["primaryTeamName"] as? String,
              let createdAt = record["createdAt"] as? Date,
              let updatedAt = record["updatedAt"] as? Date else {
            return nil
        }
        
        self.id = record.recordID.recordName
        self.username = username
        self.primaryTeamId = primaryTeamId
        self.primaryTeamName = primaryTeamName
        self.customRivals = record["customRivals"] as? [String] ?? []
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
    
    func toCKRecord() -> CKRecord {
        let recordID = CKRecord.ID(recordName: id)
        let record = CKRecord(recordType: "UserProfile", recordID: recordID)
        
        record["username"] = username as CKRecordValue
        record["primaryTeamId"] = primaryTeamId as CKRecordValue
        record["primaryTeamName"] = primaryTeamName as CKRecordValue
        record["customRivals"] = customRivals as CKRecordValue
        record["createdAt"] = createdAt as CKRecordValue
        record["updatedAt"] = updatedAt as CKRecordValue
        
        return record
    }
}

