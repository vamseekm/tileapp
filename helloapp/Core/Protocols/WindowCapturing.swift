//
//  WindowCapturing.swift
//  helloapp
//
//  Protocol abstraction for window capture functionality.
//  Enables dependency injection and testing.
//

import AppKit
import CoreGraphics

/// Protocol for window capture functionality
protocol WindowCapturing {
    /// Captures thumbnails for all windows of an app
    func captureThumbnails(for app: RunningApp) async throws -> [WindowThumbnail]

    /// Captures thumbnails for a specific list of windows (Batch mode)
    func captureThumbnails(windowIDs: [CGWindowID], processID: pid_t) async throws -> [WindowThumbnail]

    /// Captures thumbnail for a single window
    func captureThumbnail(windowID: CGWindowID, processID: pid_t) async throws -> WindowThumbnail?
}

/// Default implementation that wraps the static WindowCaptureService
final class DefaultWindowCapturer: WindowCapturing {
    static let shared = DefaultWindowCapturer()

    private init() {}

    func captureThumbnails(for app: RunningApp) async throws -> [WindowThumbnail] {
        try await WindowCaptureService.captureThumbnails(for: app)
    }

    func captureThumbnails(windowIDs: [CGWindowID], processID: pid_t) async throws -> [WindowThumbnail] {
        try await WindowCaptureService.captureThumbnails(windowIDs: windowIDs, processID: processID)
    }

    func captureThumbnail(windowID: CGWindowID, processID: pid_t) async throws -> WindowThumbnail? {
        try await WindowCaptureService.captureThumbnail(windowID: windowID, processID: processID)
    }
}
