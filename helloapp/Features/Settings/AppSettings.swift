//
//  AppSettings.swift
//  helloapp
//
//  Created by Buddy on 24/11/25.
//

import SwiftUI
import Combine

enum SidebarOpacity: String, CaseIterable {
    case transparent = "transparent"
    case semiTransparent = "semiTransparent"
    case opaque = "opaque"

    var displayName: String {
        switch self {
        case .transparent: return "Transparent"
        case .semiTransparent: return "Semi-transparent"
        case .opaque: return "Opaque"
        }
    }
}

class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private static let sortByLastAccessedKey = "sortByLastAccessed"
    private static let customAppOrderKey = "customAppOrder"
    private static let sidebarOpacityKey = "sidebarOpacity"

    @Published var sortByLastAccessed: Bool {
        didSet {
            UserDefaults.standard.set(sortByLastAccessed, forKey: Self.sortByLastAccessedKey)
        }
    }

    @Published var customAppOrder: [String] {
        didSet {
            UserDefaults.standard.set(customAppOrder, forKey: Self.customAppOrderKey)
        }
    }

    @Published var sidebarOpacity: SidebarOpacity {
        didSet {
            UserDefaults.standard.set(sidebarOpacity.rawValue, forKey: Self.sidebarOpacityKey)
        }
    }

    private init() {
        self.sortByLastAccessed = UserDefaults.standard.object(forKey: Self.sortByLastAccessedKey) as? Bool ?? false
        self.customAppOrder = UserDefaults.standard.stringArray(forKey: Self.customAppOrderKey) ?? []
        if let savedOpacity = UserDefaults.standard.string(forKey: Self.sidebarOpacityKey),
           let opacity = SidebarOpacity(rawValue: savedOpacity) {
            self.sidebarOpacity = opacity
        } else {
            self.sidebarOpacity = .semiTransparent
        }
    }
}

