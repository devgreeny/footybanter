//
//  UserPreferences.swift
//  Banter
//
//  Created by Noah Guarini on 11/1/25.
//

import Foundation

/// Local storage for user preferences using UserDefaults
class UserPreferences {
    static let shared = UserPreferences()
    
    private let defaults = UserDefaults.standard
    
    // Keys
    private let selectedTeamIdKey = "selectedTeamId"
    private let selectedTeamNameKey = "selectedTeamName"
    private let usernameKey = "username"
    private let customRivalsKey = "customRivals"
    private let favoriteTeamsKey = "favoriteTeams"
    private let hasCompletedOnboardingKey = "hasCompletedOnboarding"
    
    private init() {}
    
    // MARK: - Selected Team
    
    var selectedTeam: PremierLeagueTeam? {
        get {
            guard let teamId = defaults.object(forKey: selectedTeamIdKey) as? Int else {
                return nil
            }
            return PremierLeagueTeams.allTeams.first { $0.id == teamId }
        }
        set {
            if let team = newValue {
                defaults.set(team.id, forKey: selectedTeamIdKey)
                defaults.set(team.name, forKey: selectedTeamNameKey)
            } else {
                defaults.removeObject(forKey: selectedTeamIdKey)
                defaults.removeObject(forKey: selectedTeamNameKey)
            }
        }
    }
    
    // MARK: - Username
    
    var username: String? {
        get {
            defaults.string(forKey: usernameKey)
        }
        set {
            defaults.set(newValue, forKey: usernameKey)
        }
    }
    
    // MARK: - Custom Rivals
    
    var customRivals: [String] {
        get {
            defaults.stringArray(forKey: customRivalsKey) ?? []
        }
        set {
            defaults.set(newValue, forKey: customRivalsKey)
        }
    }
    
    func addCustomRival(_ teamName: String) {
        var rivals = customRivals
        if !rivals.contains(teamName) {
            rivals.append(teamName)
            customRivals = rivals
        }
    }
    
    func removeCustomRival(_ teamName: String) {
        var rivals = customRivals
        rivals.removeAll { $0 == teamName }
        customRivals = rivals
    }
    
    // MARK: - Favorite Teams
    
    var favoriteTeams: [String] {
        get {
            defaults.stringArray(forKey: favoriteTeamsKey) ?? []
        }
        set {
            defaults.set(newValue, forKey: favoriteTeamsKey)
        }
    }
    
    func addFavoriteTeam(_ teamName: String) {
        var favorites = favoriteTeams
        if !favorites.contains(teamName) {
            favorites.append(teamName)
            favoriteTeams = favorites
        }
    }
    
    func removeFavoriteTeam(_ teamName: String) {
        var favorites = favoriteTeams
        favorites.removeAll { $0 == teamName }
        favoriteTeams = favorites
    }
    
    // MARK: - Onboarding
    
    var hasCompletedOnboarding: Bool {
        get {
            defaults.bool(forKey: hasCompletedOnboardingKey)
        }
        set {
            defaults.set(newValue, forKey: hasCompletedOnboardingKey)
        }
    }
    
    // MARK: - Reset
    
    func reset() {
        defaults.removeObject(forKey: selectedTeamIdKey)
        defaults.removeObject(forKey: selectedTeamNameKey)
        defaults.removeObject(forKey: usernameKey)
        defaults.removeObject(forKey: customRivalsKey)
        defaults.removeObject(forKey: favoriteTeamsKey)
        defaults.removeObject(forKey: hasCompletedOnboardingKey)
    }
}

