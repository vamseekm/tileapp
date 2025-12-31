//
//  AppConstants.swift
//  helloapp
//
//  Centralized constants for the application.
//

import Foundation
import CoreGraphics

enum AppConstants {

    // MARK: - Window Detection

    enum Window {
        /// Minimum window size to be considered valid
        static let minimumSize = CGSize(width: 50, height: 50)

        /// Polling interval for window updates (in seconds)
        static let pollInterval: TimeInterval = 0.5

        /// Delay before resuming monitoring after screen configuration change
        static let screenConfigurationDelay: TimeInterval = 2.0

        /// Delay after screen changes before rebuilding triggers
        static let screenUpdateDebounceDelay: TimeInterval = 1.0
    }

    // MARK: - UI Layout

    enum Layout {
        /// Icon dimensions and spacing
        static let iconWidth: CGFloat = 48
        static let iconSpacing: CGFloat = 8
        static let thumbnailSpacing: CGFloat = 12

        /// Padding values
        static let horizontalPadding: CGFloat = 44
        static let verticalPadding: CGFloat = 16
        static let topPadding: CGFloat = 16

        /// Row dimensions
        static let rowHeight: CGFloat = 108
        static let rowLabelHeight: CGFloat = 16
        static let rowSpacing: CGFloat = 0

        /// Footer and header
        static let footerHeight: CGFloat = 44
        static let titleHeaderHeight: CGFloat = 28

        /// Size constraints
        static let minWidth: CGFloat = 300
        static let minHeight: CGFloat = 200
        static let screenMargin: CGFloat = 40

        /// Thumbnail height
        static let thumbnailHeight: CGFloat = 80

        /// Sidebar corner radius (Apple standard large radius)
        static let sidebarCornerRadius: CGFloat = 12
    }

    // MARK: - Animation Timing

    enum Timing {
        /// Sidebar visibility delay
        static let sidebarHideDelay: TimeInterval = 0.5

        /// Intro animation duration
        static let introAnimationDuration: TimeInterval = 1.5
        static let introFadeOutDelay: TimeInterval = 0.3

        /// Window focus retry sleep (nanoseconds)
        static let focusRetrySleepNanos: UInt64 = 50_000_000 // 0.05s
        static let focusActionSleepNanos: UInt64 = 20_000_000 // 0.02s

        /// Tiling retry interval
        static let tilingRetryIntervalNanos: UInt64 = 20_000_000 // 0.02s

        /// Thumbnail refresh interval after tiling (seconds)
        static let thumbnailRefreshInterval: TimeInterval = 0.5

        /// Close window delay before refresh
        static let closeWindowRefreshDelay: UInt64 = 500_000_000 // 0.5s
    }

    // MARK: - Thresholds

    enum Thresholds {
        /// Frame difference threshold for considering window position changed
        static let frameDifferenceThreshold: CGFloat = 5.0

        /// Target frame difference for successful tiling
        static let tilingSuccessThreshold: CGFloat = 20.0

        /// Maximum focus retry attempts
        static let focusMaxRetries: Int = 5

        /// Maximum tiling adjustment iterations
        static let tilingMaxIterations: Int = 3
    }

    // MARK: - UserDefaults Keys

    enum UserDefaultsKeys {
        static let sortByLastAccessed = "sortByLastAccessed"
        static let customAppOrder = "customAppOrder"
        static let sidebarOpacity = "sidebarOpacity"
        static let sideBarPosition = "SideBarPosition"
    }
}
