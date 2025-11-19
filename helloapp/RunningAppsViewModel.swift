import SwiftUI
import AppKit
import Combine

class RunningAppsViewModel: ObservableObject {
    @Published var runningApps: [RunningApp] = []
    @Published var windowThumbnails: [String: [WindowThumbnail]] = [:]
    @Published var loadingApps: Set<String> = []
    @Published var maxThumbnailCount: Int = 0
    @Published var isInitialLoadComplete: Bool = false
    @Published var hoveredWindowTitle: String? = nil
    @Published var hoveredAppId: String? = nil
    @Published var hoveredThumbnail: WindowThumbnail? = nil
    
    private var monitorTask: Task<Void, Never>?
    
    private func recalculateMaxThumbnails() {
        var maxCount = 0
        for (_, thumbnails) in windowThumbnails {
            maxCount = max(maxCount, thumbnails.count)
        }
        self.maxThumbnailCount = maxCount
    }
    
    @MainActor
    func startMonitoring() {
        stopMonitoring()
        
        // Initial fetch
        Task {
            await checkForUpdates()
        }
        
        // Start polling loop for app/window changes
        monitorTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000) // Check every 0.5 seconds
                if !Task.isCancelled {
                    await checkForUpdates()
                }
            }
        }
    }
    
    @MainActor
    func stopMonitoring() {
        monitorTask?.cancel()
        monitorTask = nil
    }
    
    @MainActor
    func checkForUpdates() async {
        let workspace = NSWorkspace.shared
        // Get regular apps (excluding self)
        let currentRunningApps = workspace.runningApplications
            .filter { $0.activationPolicy == .regular }
            .filter { $0.bundleIdentifier != Bundle.main.bundleIdentifier }
        
        // Get all windows once
        let processWindows = WindowDetectionService.getAllWindowIDsByProcessID()
        
        // 1. Handle Removals (Apps quit or lost all windows)
        var appsToRemove: Set<String> = []
        
        let currentBundleIDs = Set(currentRunningApps.compactMap { $0.bundleIdentifier })
        
        for app in runningApps {
            // Check if app is still running
            if !currentBundleIDs.contains(app.bundleIdentifier) {
                appsToRemove.insert(app.id)
                continue
            }
            
            // Check if app still has windows
            let windowIDs = processWindows[app.processIdentifier] ?? []
            if windowIDs.isEmpty {
                appsToRemove.insert(app.id)
            }
        }
        
        if !appsToRemove.isEmpty {
            runningApps.removeAll { appsToRemove.contains($0.id) }
            for id in appsToRemove {
                windowThumbnails.removeValue(forKey: id)
                loadingApps.remove(id)
            }
            recalculateMaxThumbnails()
        }
        
        // 2. Handle Additions and Updates
        // var initialBatchLoaded = false // Suppress warning
        
        for app in currentRunningApps {
            let processID = app.processIdentifier
            guard let bundleID = app.bundleIdentifier else { continue }
            
            let windowIDs = processWindows[processID] ?? []
            if windowIDs.isEmpty { continue }
            
            // App ID logic: use bundleID
            let appID = bundleID
            
            if let existingAppIndex = runningApps.firstIndex(where: { $0.id == appID }) {
                // App exists, check for window changes
                let existingApp = runningApps[existingAppIndex]
                
                let currentThumbnails = windowThumbnails[existingApp.id] ?? []
                let currentWindowIDs = currentThumbnails.map { $0.id }
                
                // If window IDs changed, refresh thumbnails
                if Set(windowIDs) != Set(currentWindowIDs) {
                    if !loadingApps.contains(existingApp.id) {
                        await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs)
                    }
                }
            } else {
                // New app found
                let newApp = RunningApp(
                    id: appID,
                    name: app.localizedName ?? "Unknown",
                    bundleIdentifier: bundleID,
                    icon: app.icon,
                    processIdentifier: processID
                )
                
                runningApps.append(newApp)
                runningApps.sort { $0.name < $1.name }
                await fetchWindowThumbnailsAsync(for: newApp)
            }
            
            // initialBatchLoaded = true // Remove this assignment as well
        }
        
        if !isInitialLoadComplete {
             // If we found apps, we wait for their thumbnails (loadingApps will be populated in fetchWindowThumbnailsAsync).
             // If no apps found, we are done.
             if loadingApps.isEmpty {
                 isInitialLoadComplete = true
             }
        }
    }
    
    @MainActor
    private func updateWindowThumbnailsAsync(for app: RunningApp, newWindowIDs: [CGWindowID], forceRefresh: Bool = false) async {
        // Don't set loading state for updates to avoid spinner
        
        var currentThumbnails = windowThumbnails[app.id] ?? []
        let currentWindowIDs = Set(currentThumbnails.map { $0.id })
        let newWindowIDSet = Set(newWindowIDs)
        
        // 1. Remove thumbnails for closed windows
        currentThumbnails.removeAll { !newWindowIDSet.contains($0.id) }
        
        // 2. Find new windows to capture
        let addedWindowIDs = newWindowIDSet.subtracting(currentWindowIDs)
        
        // Update state with removed windows immediately
        if !addedWindowIDs.isEmpty || currentThumbnails.count != (windowThumbnails[app.id]?.count ?? 0) {
            self.windowThumbnails[app.id] = currentThumbnails
            self.recalculateMaxThumbnails()
        }
        
        // 3. Capture new thumbnails one by one
        for windowID in addedWindowIDs {
             if let thumbnail = try? await WindowCaptureService.captureThumbnail(windowID: windowID, processID: app.processIdentifier) {
                 // Append and update state immediately
                 if var currentList = self.windowThumbnails[app.id] {
                     currentList.append(thumbnail)
                     self.windowThumbnails[app.id] = currentList
                     self.recalculateMaxThumbnails()
                 }
             }
        }
        
        // 4. If forceRefresh is true, refresh existing thumbnails
        if forceRefresh {
            // Refresh existing windows that weren't just added
            let existingWindowIDs = newWindowIDSet.intersection(currentWindowIDs)
            for windowID in existingWindowIDs {
                if let thumbnail = try? await WindowCaptureService.captureThumbnail(windowID: windowID, processID: app.processIdentifier) {
                    if var currentList = self.windowThumbnails[app.id] {
                        if let index = currentList.firstIndex(where: { $0.id == windowID }) {
                            currentList[index] = thumbnail
                            self.windowThumbnails[app.id] = currentList
                        }
                    }
                }
            }
        }
    }

    @MainActor
    private func fetchWindowThumbnailsAsync(for app: RunningApp) async {
        loadingApps.insert(app.id)
        
        do {
            let thumbnails = try await WindowCaptureService.captureThumbnails(for: app)
            self.windowThumbnails[app.id] = thumbnails
            self.recalculateMaxThumbnails()
            self.loadingApps.remove(app.id)
        } catch {
            self.windowThumbnails[app.id] = []
            self.recalculateMaxThumbnails()
            self.loadingApps.remove(app.id)
        }
        
        if !isInitialLoadComplete && loadingApps.isEmpty {
            isInitialLoadComplete = true
        }
    }
    
    
    func focusWindow(windowID: CGWindowID) {
        print("Focusing window - Window ID: \(windowID)")
        guard let thumbnail = findThumbnail(windowID: windowID) else {
            print("Warning: Could not find thumbnail for window ID: \(windowID)")
            return
        }
        
        Task {
            await WindowFocusService.focusWindow(windowID: windowID, thumbnail: thumbnail)
            
            // Force refresh thumbnails for the app that owns the window
            if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                // 1. Refresh the specific focused window thumbnail immediately
                if let updatedThumbnail = try? await WindowCaptureService.captureThumbnail(windowID: windowID, processID: app.processIdentifier) {
                    if var currentList = self.windowThumbnails[app.id] {
                        if let index = currentList.firstIndex(where: { $0.id == windowID }) {
                            currentList[index] = updatedThumbnail
                            self.windowThumbnails[app.id] = currentList
                        }
                    }
                }
                
                // 2. Get current window IDs for this app
                let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
                // 3. Update other thumbnails without full rebuild (no spinner)
                await updateWindowThumbnailsAsync(for: app, newWindowIDs: windowIDs)
            }
            
            // Scan for window changes and refresh thumbnails after focus
            await checkForUpdates()
        }
    }
    
    private func findThumbnail(windowID: CGWindowID) -> WindowThumbnail? {
        for (_, thumbnails) in windowThumbnails {
            if let thumbnail = thumbnails.first(where: { $0.id == windowID }) {
                return thumbnail
            }
        }
        return nil
    }
}

