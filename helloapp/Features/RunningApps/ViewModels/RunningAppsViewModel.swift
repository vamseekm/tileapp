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
    @Published var isGuiHidden: Bool = false
    
    private var cancellables = Set<AnyCancellable>()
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
        
        setupObservers()
        
        // Start polling loop for app/window changes
        monitorTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000) // Check every 0.5 seconds
                if !Task.isCancelled {
                    // Skip updates if GUI is hidden and no thumbnail is hovered
                    if !isGuiHidden || hoveredThumbnail != nil {
                        await checkForUpdates()
                    }
                }
            }
        }
    }
    
    @MainActor
    func stopMonitoring() {
        cancellables.removeAll()
        monitorTask?.cancel()
        monitorTask = nil
    }
    
    private func setupObservers() {
        let workspace = NSWorkspace.shared
        let center = workspace.notificationCenter
        
        // App Visibility
        center.publisher(for: NSApplication.didHideNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.isGuiHidden = true }
            .store(in: &cancellables)
            
        center.publisher(for: NSApplication.didUnhideNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.isGuiHidden = false }
            .store(in: &cancellables)
        
        // App Launch
        center.publisher(for: NSWorkspace.didLaunchApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                Task { await self.handleAppLaunch(app) }
            }
            .store(in: &cancellables)
        
        // App Terminate
        center.publisher(for: NSWorkspace.didTerminateApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                self.handleAppTerminate(app)
            }
            .store(in: &cancellables)
            
        // App Hide/Unhide/Activate - trigger thumbnail refresh for that app
        let refreshEvents = [
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didDeactivateApplicationNotification
        ]
        
        for event in refreshEvents {
            center.publisher(for: event)
                .receive(on: RunLoop.main)
                .sink { [weak self] notification in
                    guard let self = self,
                          let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                    Task { await self.refreshThumbnails(for: app) }
                }
                .store(in: &cancellables)
        }

        
        // App Activate - Update sort order
        center.publisher(for: NSWorkspace.didActivateApplicationNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                      let bundleID = app.bundleIdentifier else { return }
                
                Task {
                    // Get frontmost window to update its timestamp too
                    let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
                    let frontWindowID = windowIDs.first
                    
                    self.updateAccessTime(for: bundleID, windowID: frontWindowID)
                }
            }
            .store(in: &cancellables)
    }
    
    @MainActor
    func checkForUpdates() async {
        let workspace = NSWorkspace.shared
        // Get regular apps (excluding self)
        let currentRunningApps = workspace.runningApplications
            .filter { $0.activationPolicy == .regular }
            .filter { $0.bundleIdentifier != Bundle.main.bundleIdentifier }
        
        // Fetch window list once to avoid repeated system calls
        let windowList = WindowDetectionService.fetchWindowList()
        
        // Get all windows once (Bulk Fetch) using the cached list
        let (processWindows, zOrderedPIDs) = WindowDetectionService.getAllWindowIDsByProcessID(using: windowList)
        
        // Get all window info for frame detection using the cached list
        let windowInfoMap = WindowDetectionService.getWindowInfoMap(using: windowList)
        
        let baseTime = Date()
        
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
                // Do NOT remove from ThumbnailCacheService here to persist cache across temporary disappearances
            }
            recalculateMaxThumbnails()
        }
        
        // 2. Handle Additions and Updates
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
                
                // Check for frame changes
                var needsRefresh = false
                if Set(windowIDs) != Set(currentWindowIDs) {
                    needsRefresh = true
                } else {
                    // Check if any window frame changed significantly
                    for thumbnail in currentThumbnails {
                        if let info = windowInfoMap[thumbnail.id],
                           let currentFrame = WindowDetectionService.extractFrame(from: info) {
                            // Compare frames with some tolerance
                            if abs(currentFrame.origin.x - thumbnail.windowFrame.origin.x) > 5 ||
                               abs(currentFrame.origin.y - thumbnail.windowFrame.origin.y) > 5 ||
                               abs(currentFrame.width - thumbnail.windowFrame.width) > 5 ||
                               abs(currentFrame.height - thumbnail.windowFrame.height) > 5 {
                                needsRefresh = true
                                break
                            }
                        }
                    }
                }
                
                if needsRefresh {
                    if !loadingApps.contains(existingApp.id) {
                        // If frame changed, we need to force refresh to capture new image
                        let force = Set(windowIDs) == Set(currentWindowIDs) // If IDs same but frame diff, force refresh
                        await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs, forceRefresh: force)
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
                
                // Set initial lastAccessed based on Z-order
                if let rank = zOrderedPIDs.firstIndex(of: processID) {
                    // Higher rank (lower index) = more recent
                    // We subtract rank seconds from baseTime
                    let timeOffset = TimeInterval(rank)
                    runningApps[runningApps.count - 1].lastAccessed = baseTime.addingTimeInterval(-timeOffset)
                }
                
                sortRunningApps()
                
                // Check cache first
                if let cachedThumbnails = await ThumbnailCacheService.shared.getThumbnails(for: newApp.id) {
                    self.windowThumbnails[newApp.id] = cachedThumbnails
                    self.recalculateMaxThumbnails()
                    // Trigger background refresh
                    Task {
                        await fetchWindowThumbnailsAsync(for: newApp, forceRefresh: true)
                    }
                } else {
                    await fetchWindowThumbnailsAsync(for: newApp)
                }
            }
        }
        
        if !isInitialLoadComplete {
             if loadingApps.isEmpty {
                 isInitialLoadComplete = true
             }
        }
    }
    
    @MainActor
    private func handleAppLaunch(_ app: NSRunningApplication) async {
        // Used by notification observer
        guard app.activationPolicy == .regular,
              app.bundleIdentifier != Bundle.main.bundleIdentifier,
              let bundleID = app.bundleIdentifier else { return }
              
        if runningApps.contains(where: { $0.bundleIdentifier == bundleID }) {
            await refreshThumbnails(for: app)
            return
        }
        
        let newApp = RunningApp(
            id: bundleID,
            name: app.localizedName ?? "Unknown",
            bundleIdentifier: bundleID,
            icon: app.icon,
            processIdentifier: app.processIdentifier
        )
        
        let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
        if !windowIDs.isEmpty {
                runningApps.append(newApp)
                sortRunningApps()
                
                // Check cache first
            if let cachedThumbnails = await ThumbnailCacheService.shared.getThumbnails(for: newApp.id) {
                self.windowThumbnails[newApp.id] = cachedThumbnails
                self.recalculateMaxThumbnails()
                // Trigger background refresh
                Task {
                    await fetchWindowThumbnailsAsync(for: newApp, forceRefresh: true)
                }
            } else {
                await fetchWindowThumbnailsAsync(for: newApp)
            }
        }

    }
    
    @MainActor
    private func handleAppTerminate(_ app: NSRunningApplication) {
        guard let bundleID = app.bundleIdentifier else { return }
        if let appToRemove = runningApps.first(where: { $0.bundleIdentifier == bundleID }) {
            removeApp(id: appToRemove.id)
        }
    }
    
    @MainActor
    private func removeApp(id: String) {
        runningApps.removeAll { $0.id == id }
        windowThumbnails.removeValue(forKey: id)
        loadingApps.remove(id)
        recalculateMaxThumbnails()
        // Note: We are NOT clearing the cache in ThumbnailCacheService to keep it for next launch/re-detection
    }
    
    @MainActor
    private func refreshThumbnails(for app: NSRunningApplication, forceRefresh: Bool = false) async {
        guard let bundleID = app.bundleIdentifier,
              let existingApp = runningApps.first(where: { $0.bundleIdentifier == bundleID }) else { return }
              
        let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
        
        if windowIDs.isEmpty {
            await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: [])
        } else {
            await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs, forceRefresh: forceRefresh)
        }
    }
    
    @MainActor
    private func refreshThumbnailsAnimated(for app: NSRunningApplication, forceRefresh: Bool = false) async {
        guard let bundleID = app.bundleIdentifier,
              let existingApp = runningApps.first(where: { $0.bundleIdentifier == bundleID }) else { return }
              
        let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
        
        if windowIDs.isEmpty {
            await updateWindowThumbnailsAsyncAnimated(for: existingApp, newWindowIDs: [])
        } else {
            await updateWindowThumbnailsAsyncAnimated(for: existingApp, newWindowIDs: windowIDs, forceRefresh: forceRefresh)
        }
    }

    @MainActor
    private func updateWindowThumbnailsAsync(for app: RunningApp, newWindowIDs: [CGWindowID], forceRefresh: Bool = false) async {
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
            await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: currentThumbnails)
        }
        
        // 3. Capture new thumbnails in batch
        if !addedWindowIDs.isEmpty {
            do {
                let newThumbnails = try await WindowCaptureService.captureThumbnails(
                    windowIDs: Array(addedWindowIDs),
                    processID: app.processIdentifier
                )
                
                if !newThumbnails.isEmpty {
                    if var currentList = self.windowThumbnails[app.id] {
                        // Merge unique
                        for thumbnail in newThumbnails {
                            if !currentList.contains(where: { $0.id == thumbnail.id }) {
                                currentList.append(thumbnail)
                            }
                        }
                        self.windowThumbnails[app.id] = currentList
                        
                        // Sort using helper
                        self.sortThumbnailsByZOrder(for: app.id, orderedIDs: newWindowIDs)
                        
                        self.recalculateMaxThumbnails()
                        
                        if let updatedList = self.windowThumbnails[app.id] {
                            await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: updatedList)
                        }
                    }
                }
            } catch {
                print("RunningAppsViewModel: Failed to batch capture new windows: \(error)")
            }
        }
        
        // 4. If forceRefresh is true, batch refresh existing thumbnails
        if forceRefresh {
            let existingWindowIDs = Array(newWindowIDSet.intersection(currentWindowIDs))
            if !existingWindowIDs.isEmpty {
                do {
                    let refreshedThumbnails = try await WindowCaptureService.captureThumbnails(
                        windowIDs: existingWindowIDs,
                        processID: app.processIdentifier
                    )
                    
                    if var currentList = self.windowThumbnails[app.id] {
                        var changed = false
                        for refreshed in refreshedThumbnails {
                            if let index = currentList.firstIndex(where: { $0.id == refreshed.id }) {
                                currentList[index] = refreshed
                                changed = true
                            }
                        }
                        
                        if changed {
                            self.windowThumbnails[app.id] = currentList
                            await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: currentList)
                        }
                    }
                } catch {
                    print("RunningAppsViewModel: Failed to batch refresh windows: \(error)")
                }
            }
        }
    }
    
    @MainActor
    private func updateWindowThumbnailsAsyncAnimated(for app: RunningApp, newWindowIDs: [CGWindowID], forceRefresh: Bool = false) async {
        var currentThumbnails = windowThumbnails[app.id] ?? []
        let currentWindowIDs = Set(currentThumbnails.map { $0.id })
        let newWindowIDSet = Set(newWindowIDs)
        
        // 1. Remove thumbnails for closed windows
        currentThumbnails.removeAll { !newWindowIDSet.contains($0.id) }
        
        // 2. Find new windows to capture
        let addedWindowIDs = newWindowIDSet.subtracting(currentWindowIDs)
        
        // Update state with removed windows immediately with animation
        if !addedWindowIDs.isEmpty || currentThumbnails.count != (windowThumbnails[app.id]?.count ?? 0) {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.windowThumbnails[app.id] = currentThumbnails
                self.recalculateMaxThumbnails()
            }
            await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: currentThumbnails)
        }
        
        // 3. Capture new thumbnails in batch
        if !addedWindowIDs.isEmpty {
            do {
                let newThumbnails = try await WindowCaptureService.captureThumbnails(
                    windowIDs: Array(addedWindowIDs),
                    processID: app.processIdentifier
                )
                
                if !newThumbnails.isEmpty {
                    if var currentList = self.windowThumbnails[app.id] {
                        // Merge unique
                        for thumbnail in newThumbnails {
                            if !currentList.contains(where: { $0.id == thumbnail.id }) {
                                currentList.append(thumbnail)
                            }
                        }
                        
                        // Sort using helper
                        let sortedList = sortThumbnailsByZOrderAndReturn(thumbnails: currentList, orderedIDs: newWindowIDs, app: app)
                        
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            self.windowThumbnails[app.id] = sortedList
                            self.recalculateMaxThumbnails()
                        }
                        
                        await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: sortedList)
                    }
                }
            } catch {
                print("RunningAppsViewModel: Failed to batch capture new windows: \(error)")
            }
        }
        
        // 4. If forceRefresh is true, batch refresh existing thumbnails
        if forceRefresh {
            let existingWindowIDs = Array(newWindowIDSet.intersection(currentWindowIDs))
            if !existingWindowIDs.isEmpty {
                do {
                    let refreshedThumbnails = try await WindowCaptureService.captureThumbnails(
                        windowIDs: existingWindowIDs,
                        processID: app.processIdentifier
                    )
                    
                    if var currentList = self.windowThumbnails[app.id] {
                        var changed = false
                        for refreshed in refreshedThumbnails {
                            if let index = currentList.firstIndex(where: { $0.id == refreshed.id }) {
                                currentList[index] = refreshed
                                changed = true
                            }
                        }
                        
                        if changed {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                self.windowThumbnails[app.id] = currentList
                            }
                            await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: currentList)
                        }
                    }
                } catch {
                    print("RunningAppsViewModel: Failed to batch refresh windows: \(error)")
                }
            }
        }
    }

    @MainActor
    private func fetchWindowThumbnailsAsync(for app: RunningApp, forceRefresh: Bool = false) async {
        if !forceRefresh {
            loadingApps.insert(app.id)
        }
        
        do {
            let thumbnails = try await WindowCaptureService.captureThumbnails(for: app)
            
            // Get explicit Z-order from WindowDetectionService
            let sortedWindowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
            
            self.windowThumbnails[app.id] = thumbnails
            self.sortThumbnailsByZOrder(for: app.id, orderedIDs: sortedWindowIDs)
            
            self.recalculateMaxThumbnails()
            // Access cached sorted array
            if let sortedThumbnails = self.windowThumbnails[app.id] {
                await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: sortedThumbnails)
            }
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
        
        // Update access time immediately for UI responsiveness
        if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
            updateAccessTime(for: app.id, windowID: windowID)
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
                            // Preserve the updated access time
                            currentList[index].lastAccessed = Date()
                            self.windowThumbnails[app.id] = currentList
                            
                            // Sort again just in case
                            self.sortThumbnailsByTime(for: app.id)
                            
                            if let sortedList = self.windowThumbnails[app.id] {
                                await ThumbnailCacheService.shared.saveThumbnails(for: app.id, thumbnails: sortedList)
                            }
                        }
                    }
                }
                
                // 2. Get current window IDs for this app
                let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
                // 3. Update other thumbnails without full rebuild (no spinner)
                await updateWindowThumbnailsAsync(for: app, newWindowIDs: windowIDs)
            }
        }
    }
    
    private func updateAccessTime(for appID: String, windowID: CGWindowID? = nil) {
        // Update App Access Time
        if let index = runningApps.firstIndex(where: { $0.id == appID }) {
            var app = runningApps[index]
            app.lastAccessed = Date()
            runningApps[index] = app
            
                // Sort Apps
                sortRunningApps()
            }
        
        // Update Window Access Time
        if let windowID = windowID, var thumbnails = windowThumbnails[appID] {
            if let index = thumbnails.firstIndex(where: { $0.id == windowID }) {
                var thumbnail = thumbnails[index]
                thumbnail.lastAccessed = Date()
                thumbnails[index] = thumbnail
                windowThumbnails[appID] = thumbnails
                
                // Sort Thumbnails
                sortThumbnailsByTime(for: appID)
            }
        }
    }
    
    func closeWindow(windowID: CGWindowID) {
        print("Closing window - Window ID: \(windowID)")
        guard let thumbnail = findThumbnail(windowID: windowID) else { return }
        
        // Optimistic UI update: Remove immediately
        if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
            if var currentList = windowThumbnails[app.id] {
                currentList.removeAll { $0.id == windowID }
                windowThumbnails[app.id] = currentList
                recalculateMaxThumbnails()
            }
        }
        
        Task {
            await WindowFocusService.closeWindow(windowID: windowID, thumbnail: thumbnail)
            
            // Verify removal after a short delay
            try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
            if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                await refreshThumbnails(for: NSRunningApplication(processIdentifier: app.processIdentifier)!)
            }
        }
    }
    
    func tileWindow(windowID: CGWindowID, position: WindowTilingPosition) {
        print("Tiling window - Window ID: \(windowID) to \(position)")
        guard let thumbnail = findThumbnail(windowID: windowID) else { return }
        
        // Update access time immediately
        if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
            updateAccessTime(for: app.id, windowID: windowID)
        }
        
        Task {
            await WindowTilingService.tileWindow(windowID: windowID, thumbnail: thumbnail, position: position)
            // Note: WindowTilingService already focuses the window at the end
            
            // Refresh thumbnails to show new position/size
            if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                // Retry loop to capture updated frame
                // Sometimes the window server takes a moment to report the new frame size
                // or the animation takes longer than expected.
                for i in 1...3 {
                    let delay = Double(i) * 0.5 // 0.5s, 1.0s, 1.5s
                    try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    
                    // Check if frame has actually changed from our current known state
                    if let currentThumbnails = self.windowThumbnails[app.id],
                       let currentThumbnail = currentThumbnails.first(where: { $0.id == windowID }) {
                        
                         let newThumbnail = try? await WindowCaptureService.captureThumbnail(windowID: windowID, processID: app.processIdentifier)
                         
                         if let newThumbnail = newThumbnail,
                            newThumbnail.windowFrame != currentThumbnail.windowFrame {
                             // Frame changed! Update and break.
                             await refreshThumbnailsAnimated(for: NSRunningApplication(processIdentifier: app.processIdentifier)!, forceRefresh: true)
                             print("RunningAppsViewModel: Captured updated frame on attempt \(i)")
                             break
                         } else if i == 3 {
                             // Last attempt, force update anyway
                             await refreshThumbnailsAnimated(for: NSRunningApplication(processIdentifier: app.processIdentifier)!, forceRefresh: true)
                             print("RunningAppsViewModel: Forced update on last attempt")
                         }
                    }
                }
            }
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
    
    // MARK: - Sorting Helpers
    
    private func sortRunningApps() {
        runningApps.sort { $0.lastAccessed > $1.lastAccessed }
    }
    
    private func sortThumbnailsByTime(for appID: String) {
        if var thumbnails = windowThumbnails[appID] {
            thumbnails.sort { $0.lastAccessed > $1.lastAccessed }
            windowThumbnails[appID] = thumbnails
            // We don't automatically save/recalc here to allow flexibility,
            // but usually this is followed by UI updates.
        }
    }
    
    private func sortThumbnailsByZOrder(for appID: String, orderedIDs: [CGWindowID]) {
        if var thumbnails = windowThumbnails[appID] {
            thumbnails.sort { (t1, t2) -> Bool in
                let idx1 = orderedIDs.firstIndex(of: t1.id) ?? Int.max
                let idx2 = orderedIDs.firstIndex(of: t2.id) ?? Int.max
                return idx1 < idx2
            }
            
            // Update timestamps to match Z-order
            if let app = runningApps.first(where: { $0.id == appID }) {
                let appLastAccessed = app.lastAccessed
                for i in 0..<thumbnails.count {
                    thumbnails[i].lastAccessed = appLastAccessed.addingTimeInterval(-Double(i) * 0.01)
                }
            }
            
            windowThumbnails[appID] = thumbnails
        }
    }
    
    private func sortThumbnailsByZOrderAndReturn(thumbnails: [WindowThumbnail], orderedIDs: [CGWindowID], app: RunningApp) -> [WindowThumbnail] {
        var sortedThumbnails = thumbnails
        
        sortedThumbnails.sort { (t1, t2) -> Bool in
            let idx1 = orderedIDs.firstIndex(of: t1.id) ?? Int.max
            let idx2 = orderedIDs.firstIndex(of: t2.id) ?? Int.max
            return idx1 < idx2
        }
        
        // Update timestamps to match Z-order
        let appLastAccessed = app.lastAccessed
        for i in 0..<sortedThumbnails.count {
            sortedThumbnails[i].lastAccessed = appLastAccessed.addingTimeInterval(-Double(i) * 0.01)
        }
        
        return sortedThumbnails
    }
}

