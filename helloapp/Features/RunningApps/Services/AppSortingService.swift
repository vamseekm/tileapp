//
//  AppSortingService.swift
//  helloapp
//
//  Handles sorting logic for running apps and window thumbnails.
//  Extracted from RunningAppsViewModel for better separation of concerns.
//

import Foundation
import CoreGraphics
import SwiftUI

/// Service responsible for sorting running apps and their window thumbnails
struct AppSortingService {

    // MARK: - App Sorting

    /// Sorts apps based on the current sorting preference
    /// - Parameters:
    ///   - apps: The array of running apps to sort
    ///   - sortByLastAccessed: Whether to sort by last accessed time
    ///   - customOrder: Custom app order (only used when sortByLastAccessed is false)
    /// - Returns: Sorted array of running apps
    static func sortApps(
        _ apps: [RunningApp],
        sortByLastAccessed: Bool,
        customOrder: [String]
    ) -> [RunningApp] {
        var sortedApps = apps

        if sortByLastAccessed {
            sortedApps.sort { $0.lastAccessed > $1.lastAccessed }
        } else if !customOrder.isEmpty {
            sortedApps.sort { app1, app2 in
                let index1 = customOrder.firstIndex(of: app1.id) ?? Int.max
                let index2 = customOrder.firstIndex(of: app2.id) ?? Int.max
                return index1 < index2
            }
        }

        return sortedApps
    }

    /// Sorts apps in place based on the current sorting preference
    /// - Parameters:
    ///   - apps: The array of running apps to sort (mutated in place)
    ///   - sortByLastAccessed: Whether to sort by last accessed time
    ///   - customOrder: Custom app order (only used when sortByLastAccessed is false)
    static func sortAppsInPlace(
        _ apps: inout [RunningApp],
        sortByLastAccessed: Bool,
        customOrder: [String]
    ) {
        if sortByLastAccessed {
            apps.sort { $0.lastAccessed > $1.lastAccessed }
        } else if !customOrder.isEmpty {
            apps.sort { app1, app2 in
                let index1 = customOrder.firstIndex(of: app1.id) ?? Int.max
                let index2 = customOrder.firstIndex(of: app2.id) ?? Int.max
                return index1 < index2
            }
        }
    }

    // MARK: - Thumbnail Sorting

    /// Sorts thumbnails by last accessed time
    /// - Parameters:
    ///   - thumbnails: The array of thumbnails to sort
    ///   - sortByLastAccessed: Whether to sort by last accessed time
    /// - Returns: Sorted array of thumbnails
    static func sortThumbnails(
        _ thumbnails: [WindowThumbnail],
        sortByLastAccessed: Bool
    ) -> [WindowThumbnail] {
        guard sortByLastAccessed else { return thumbnails }

        var sorted = thumbnails
        sorted.sort { $0.lastAccessed > $1.lastAccessed }
        return sorted
    }

    // MARK: - Z-Order Time Assignment

    /// Assigns last accessed times based on Z-order ranking
    /// - Parameters:
    ///   - apps: The apps to update (mutated in place)
    ///   - zOrderedPIDs: Process IDs in Z-order (front to back)
    ///   - baseTime: The base time to use for calculations
    static func assignZOrderTimes(
        to apps: inout [RunningApp],
        zOrderedPIDs: [pid_t],
        baseTime: Date = Date()
    ) {
        for i in 0..<apps.count {
            if let rank = zOrderedPIDs.firstIndex(of: apps[i].processIdentifier) {
                let timeOffset = TimeInterval(rank)
                apps[i].lastAccessed = baseTime.addingTimeInterval(-timeOffset)
            }
        }
    }

    /// Assigns last accessed times to thumbnails based on Z-order
    /// - Parameters:
    ///   - thumbnails: The thumbnails to update (mutated in place)
    ///   - sortedWindowIDs: Window IDs in Z-order (front to back)
    ///   - baseTime: The base time to use for calculations
    static func assignZOrderTimes(
        to thumbnails: inout [WindowThumbnail],
        sortedWindowIDs: [CGWindowID],
        baseTime: Date = Date()
    ) {
        for i in 0..<thumbnails.count {
            if let rank = sortedWindowIDs.firstIndex(of: thumbnails[i].id) {
                thumbnails[i].lastAccessed = baseTime.addingTimeInterval(-Double(rank) * 0.1)
            }
        }
    }

    // MARK: - Reordering

    /// Moves an app from one position to another
    /// - Parameters:
    ///   - apps: The array of apps (mutated in place)
    ///   - source: Source indices
    ///   - destination: Destination index
    /// - Returns: The new order of app IDs for persistence
    static func moveApp(
        in apps: inout [RunningApp],
        from source: IndexSet,
        to destination: Int
    ) -> [String] {
        apps.move(fromOffsets: source, toOffset: destination)
        return apps.map { $0.id }
    }

    /// Moves an app by ID to a new position
    /// - Parameters:
    ///   - apps: The array of apps (mutated in place)
    ///   - fromId: The ID of the app to move
    ///   - toId: The ID of the app to move next to
    /// - Returns: The new order of app IDs for persistence, or nil if move failed
    static func moveApp(
        in apps: inout [RunningApp],
        fromId: String,
        toId: String
    ) -> [String]? {
        guard let fromIndex = apps.firstIndex(where: { $0.id == fromId }),
              let toIndex = apps.firstIndex(where: { $0.id == toId }) else {
            return nil
        }

        let app = apps.remove(at: fromIndex)
        let adjustedIndex = fromIndex < toIndex ? toIndex : toIndex
        apps.insert(app, at: adjustedIndex)

        return apps.map { $0.id }
    }
}
