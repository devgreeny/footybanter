//
//  AppConfig.swift
//  Banter
//
//  App-wide configuration settings
//

import Foundation

struct AppConfig {
    /// Enable verbose logging for debugging
    /// Set to `false` for production to reduce console noise
    static let verboseLogging = false
    
    /// Enable error logging (always recommended)
    static let errorLogging = true
    
    /// Enable important lifecycle logs (app init, auth, etc.)
    static let lifecycleLogging = true
}

