//
//  WindowDetecting.swift
//  helloapp
//
//  Protocol abstraction for window detection functionality.
//  Enables dependency injection and testing.
//

import AppKit
import CoreGraphics

/// Represents basic window information
struct WindowInfo {
    let windowID: CGWindowID
    let ownerPID: pid_t
    let frame: CGRect
    let title: String?
    let layer: Int
}

/// Protocol for window detection functionality
protocol WindowDetecting {
    /// Fetches the current list of on-screen windows
    func fetchWindowList() -> [[String: Any]]

    /// Checks if a process has visible windows
    func hasWindows(processID: pid_t) -> Bool

    /// Gets sorted list of valid window IDs for a process (Z-order: front to back)
    func getSortedWindowIDs(for processID: pid_t) -> [CGWindowID]

    /// Gets a map of Process ID to list of sorted valid window IDs
    func getAllWindowIDsByProcessID() -> (map: [pid_t: [CGWindowID]], zOrderedPIDs: [pid_t])

    /// Gets window information by window ID
    func getWindowInfo(windowID: CGWindowID) -> [String: Any]?

    /// Gets a map of Window ID to window info dictionary
    func getWindowInfoMap() -> [CGWindowID: [String: Any]]

    /// Extracts frame from window info dictionary
    func extractFrame(from windowInfo: [String: Any]) -> CGRect?
}

/// Default implementation that wraps the static WindowDetectionService
final class DefaultWindowDetector: WindowDetecting {
    static let shared = DefaultWindowDetector()

    private init() {}

    func fetchWindowList() -> [[String: Any]] {
        WindowDetectionService.fetchWindowList()
    }

    func hasWindows(processID: pid_t) -> Bool {
        WindowDetectionService.hasWindows(processID: processID)
    }

    func getSortedWindowIDs(for processID: pid_t) -> [CGWindowID] {
        WindowDetectionService.getSortedWindowIDs(for: processID)
    }

    func getAllWindowIDsByProcessID() -> (map: [pid_t: [CGWindowID]], zOrderedPIDs: [pid_t]) {
        WindowDetectionService.getAllWindowIDsByProcessID()
    }

    func getWindowInfo(windowID: CGWindowID) -> [String: Any]? {
        WindowDetectionService.getWindowInfo(windowID: windowID)
    }

    func getWindowInfoMap() -> [CGWindowID: [String: Any]] {
        WindowDetectionService.getWindowInfoMap()
    }

    func extractFrame(from windowInfo: [String: Any]) -> CGRect? {
        WindowDetectionService.extractFrame(from: windowInfo)
    }
}
