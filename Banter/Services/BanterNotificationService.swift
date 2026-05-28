//
//  BanterNotificationService.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation
import UserNotifications

class BanterNotificationService {
    static let shared = BanterNotificationService()
    
    private init() {}
    
    // MARK: - Permission
    
    func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            
            if granted {
                print("✅ Notification permission granted")
            } else {
                print("❌ Notification permission denied")
            }
            
            return granted
        } catch {
            print("❌ Error requesting notification permission: \(error)")
            return false
        }
    }
    
    // MARK: - Send Banter Alert
    
    func sendBanterAlert(matchId: Int = 0, rivalTeam: String, score: String, minute: Int) {
        let content = UNMutableNotificationContent()
        content.title = "🔥 Banter Alert!"
        content.body = "\(rivalTeam) is losing \(score)! Post your banter"
        content.sound = .default
        content.categoryIdentifier = "BANTER_ALERT"
        
        // Add custom data
        content.userInfo = [
            "matchId": matchId,
            "rivalTeam": rivalTeam,
            "score": score,
            "minute": minute,
            "timestamp": Date().timeIntervalSince1970
        ]
        
        // Trigger immediately
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        
        let request = UNNotificationRequest(
            identifier: "banter_\(matchId)_\(rivalTeam)_\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("❌ Error sending notification: \(error)")
            } else {
                print("✅ Banter alert sent: \(rivalTeam) losing \(score) at \(minute)'")
            }
        }
    }
    
    // MARK: - Clear Notifications
    
    func clearAllNotifications() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}

