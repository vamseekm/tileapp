//
//  Models.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import CoreGraphics

struct RunningApp: Identifiable, Hashable, Equatable {
    let id: String
    let name: String
    let bundleIdentifier: String
    let icon: NSImage?
    let processIdentifier: pid_t
    var lastAccessed: Date = Date()
    
    static func == (lhs: RunningApp, rhs: RunningApp) -> Bool {
        return lhs.id == rhs.id
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct WindowThumbnail: Identifiable, Equatable {
    let id: CGWindowID
    let image: NSImage
    let windowTitle: String
    let windowFrame: CGRect
    let processID: pid_t
    let isLight: Bool
    var lastAccessed: Date = Date()
    
    static func == (lhs: WindowThumbnail, rhs: WindowThumbnail) -> Bool {
        return lhs.id == rhs.id &&
               lhs.windowFrame == rhs.windowFrame &&
               lhs.processID == rhs.processID &&
               lhs.windowTitle == rhs.windowTitle &&
               lhs.isLight == rhs.isLight &&
               lhs.lastAccessed == rhs.lastAccessed &&
               lhs.image === rhs.image
    }
}

struct AppConfig {
    nonisolated static let unfocusedFPS: Int = 1
    nonisolated static let focusedFPS: Int = 1
}

