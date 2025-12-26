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
    
    private var sortByLastAccessed: Bool {
        AppSettings.shared.sortByLastAccessed
    }
    
    // MARK: - Private Helpers
    
    private func recalculateMaxThumbnails() {
        var maxCount = 0
        for (_, thumbnails) in windowThumbnails {
            maxCount = max(maxCount, thumbnails.count)
        }
        self.maxThumbnailCount = maxCount
    }
    
    // MARK: - Monitoring
    
    @MainActor
    func startMonitoring() {
        stopMonitoring()
        Task { await checkForUpdates() }
        setupObservers()
        
        monitorTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                if !Task.isCancelled {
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
        let center = NSWorkspace.shared.notificationCenter
        
        center.publisher(for: NSApplication.didHideNotification)
            .sink { [weak self] _ in self?.isGuiHidden = true }
            .store(in: &cancellables)
            
        center.publisher(for: NSApplication.didUnhideNotification)
            .sink { [weak self] _ in self?.isGuiHidden = false }
            .store(in: &cancellables)
        
        center.publisher(for: NSWorkspace.didLaunchApplicationNotification)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                Task { await self.handleAppLaunch(app) }
            }
            .store(in: &cancellables)
        
        center.publisher(for: NSWorkspace.didTerminateApplicationNotification)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                self.handleAppTerminate(app)
            }
            .store(in: &cancellables)
            
        let refreshEvents = [
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didDeactivateApplicationNotification
        ]
        
        for event in refreshEvents {
            center.publisher(for: event)
                .sink { [weak self] notification in
                    guard let self = self,
                          let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                    Task { await self.refreshThumbnails(for: app) }
                }
                .store(in: &cancellables)
        }
        
        // Listen for screen changes to pause monitoring to avoid "invalid display identifier" hangs
        center.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                self?.handleScreenParametersChange()
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Screen Change Handling
    
    // Flag to pause updates during screen reconfiguration
    private var isScreenConfiguring = false
    private var screenConfigResetTask: DispatchWorkItem?
    
    @MainActor
    private func handleScreenParametersChange() {
        print("RunningAppsViewModel: Screen parameters changed. Pausing monitoring.")
        isScreenConfiguring = true
        
        screenConfigResetTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            print("RunningAppsViewModel: Resuming monitoring.")
            self?.isScreenConfiguring = false
            // Trigger an immediate update once stabilized
            Task { await self?.checkForUpdates() }
        }
        screenConfigResetTask = task
        
        // Wait 2 seconds for system to stabilize
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: task)
    }
    
    // MARK: - Core Update Logic
    
    @MainActor
    func checkForUpdates() async {
        // Skip updates if screens are reconfiguring to prevent hangs
        if isScreenConfiguring {
            return
        }
    
        let workspace = NSWorkspace.shared
        let currentRunningApps = workspace.runningApplications
            .filter { $0.activationPolicy == .regular }
            .filter { $0.bundleIdentifier != Bundle.main.bundleIdentifier }
        
        let windowList = WindowDetectionService.fetchWindowList()
        let (processWindows, zOrderedPIDs) = WindowDetectionService.getAllWindowIDsByProcessID(using: windowList)
        let windowInfoMap = WindowDetectionService.getWindowInfoMap(using: windowList)
        let baseTime = Date()
        
        // 1. Remove stale apps
        let currentBundleIDs = Set(currentRunningApps.compactMap { $0.bundleIdentifier })
        var appsToRemove: Set<String> = []
        
        for app in runningApps {
            if !currentBundleIDs.contains(app.bundleIdentifier) {
                appsToRemove.insert(app.id)
                continue
            }
            if (processWindows[app.processIdentifier] ?? []).isEmpty {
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
        
        // 2. Add/Update apps
        for app in currentRunningApps {
            guard let bundleID = app.bundleIdentifier else { continue }
            let processID = app.processIdentifier
            let windowIDs = processWindows[processID] ?? []
            if windowIDs.isEmpty { continue }
            
            let appID = bundleID
            
            if let existingAppIndex = runningApps.firstIndex(where: { $0.id == appID }) {
                let existingApp = runningApps[existingAppIndex]
                let currentThumbnails = windowThumbnails[existingApp.id] ?? []
                let currentWindowIDs = Set(currentThumbnails.map { $0.id })
                
                var needsRefresh = false
                if Set(windowIDs) != currentWindowIDs {
                    needsRefresh = true
                } else {
                    for thumbnail in currentThumbnails {
                        if let info = windowInfoMap[thumbnail.id],
                           let currentFrame = WindowDetectionService.extractFrame(from: info) {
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
                
                if needsRefresh && !loadingApps.contains(existingApp.id) {
                    // Only force refresh image if IDs haven't changed but frames have
                    let force = Set(windowIDs) == currentWindowIDs
                    await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs, forceRefresh: force)
                }
            } else {
                // New App
                let newApp = RunningApp(
                    id: appID,
                    name: app.localizedName ?? "Unknown",
                    bundleIdentifier: bundleID,
                    icon: app.icon,
                    processIdentifier: processID
                )
                runningApps.append(newApp)
                
                // Initial sort based on Z-order rank
                if let rank = zOrderedPIDs.firstIndex(of: processID) {
                    let timeOffset = TimeInterval(rank)
                    runningApps[runningApps.count - 1].lastAccessed = baseTime.addingTimeInterval(-timeOffset)
                }
                sortRunningApps()
                
                if let cachedThumbnails = await ThumbnailCacheService.shared.getThumbnails(for: newApp.id) {
                    self.windowThumbnails[newApp.id] = cachedThumbnails
                    self.recalculateMaxThumbnails()
                    Task { await fetchWindowThumbnailsAsync(for: newApp, forceRefresh: true) }
                } else {
                    await fetchWindowThumbnailsAsync(for: newApp)
                }
            }
        }
        
        if !isInitialLoadComplete && loadingApps.isEmpty {
            isInitialLoadComplete = true
        }
    }
    
    @MainActor
    private func handleAppLaunch(_ app: NSRunningApplication) async {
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
            
            if let cachedThumbnails = await ThumbnailCacheService.shared.getThumbnails(for: newApp.id) {
                self.windowThumbnails[newApp.id] = cachedThumbnails
                self.recalculateMaxThumbnails()
                Task { await fetchWindowThumbnailsAsync(for: newApp, forceRefresh: true) }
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
    }
    
    @MainActor
    private func refreshThumbnails(for app: NSRunningApplication, forceRefresh: Bool = false) async {
        guard let bundleID = app.bundleIdentifier,
              let existingApp = runningApps.first(where: { $0.bundleIdentifier == bundleID }) else { return }
        
        let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
        await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs, forceRefresh: forceRefresh)
    }
    
    @MainActor
    private func refreshThumbnailsAnimated(for app: NSRunningApplication, forceRefresh: Bool = false) async {
        guard let bundleID = app.bundleIdentifier,
              let existingApp = runningApps.first(where: { $0.bundleIdentifier == bundleID }) else { return }
        
        let windowIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
        await updateWindowThumbnailsAsync(for: existingApp, newWindowIDs: windowIDs, forceRefresh: forceRefresh, animated: true)
    }
    
    // MARK: - Thumbnail Update Logic
    
    @MainActor
    private func updateWindowThumbnailsAsync(for app: RunningApp, newWindowIDs: [CGWindowID], forceRefresh: Bool = false, animated: Bool = false) async {
        var currentThumbnails = windowThumbnails[app.id] ?? []
        let currentWindowIDSet = Set(currentThumbnails.map { $0.id })
        let newWindowIDSet = Set(newWindowIDs)
        
        // 1. Remove closed windows
        currentThumbnails.removeAll { !newWindowIDSet.contains($0.id) }
        
        // 2. Identify new windows
        let addedWindowIDs = newWindowIDSet.subtracting(currentWindowIDSet)
        
        // Apply removal immediately
        updateThumbnailsList(for: app.id, thumbnails: currentThumbnails, animated: animated)
        
        // 3. Capture new windows
        if !addedWindowIDs.isEmpty {
            do {
                let newThumbnails = try await WindowCaptureService.captureThumbnails(
                    windowIDs: Array(addedWindowIDs),
                    processID: app.processIdentifier
                )
                
                // Merge new thumbnails
                var updatedList = windowThumbnails[app.id] ?? []
                for thumbnail in newThumbnails {
                    if !updatedList.contains(where: { $0.id == thumbnail.id }) {
                        updatedList.append(thumbnail)
                    }
                }
                
                // For totally new windows, we can optionally set their time relative to Z-order if needed,
                // but default Date() is usually fine as they are "discovered now".
                // If we want to respect Z-Order for initial sort:
                if currentThumbnails.isEmpty && !newWindowIDs.isEmpty {
                     // Initial population logic could go here, but standard sort handles it via Date() usually.
                }
                
                updateThumbnailsList(for: app.id, thumbnails: updatedList, animated: animated)
            } catch {
                print("Error capturing new windows: \(error)")
            }
        }
        
        // 4. Refresh existing if needed
        if forceRefresh {
            let existingWindowIDs = Array(newWindowIDSet.intersection(currentWindowIDSet))
            if !existingWindowIDs.isEmpty {
                do {
                    let refreshedThumbnails = try await WindowCaptureService.captureThumbnails(
                        windowIDs: existingWindowIDs,
                        processID: app.processIdentifier
                    )
                    
                    var updatedList = windowThumbnails[app.id] ?? []
                    var changed = false
                    
                    for refreshed in refreshedThumbnails {
                        if let index = updatedList.firstIndex(where: { $0.id == refreshed.id }) {
                            var newThumbnail = refreshed
                            // CRITICAL: Preserve existing timestamp to maintain user sort order
                            newThumbnail.lastAccessed = updatedList[index].lastAccessed
                            
                            if newThumbnail != updatedList[index] {
                                updatedList[index] = newThumbnail
                                changed = true
                            }
                        }
                    }
                    
                    if changed {
                        updateThumbnailsList(for: app.id, thumbnails: updatedList, animated: animated)
                    }
                } catch {
                    print("Error refreshing windows: \(error)")
                }
            }
        }
    }
    
    @MainActor
    private func fetchWindowThumbnailsAsync(for app: RunningApp, forceRefresh: Bool = false) async {
        if !forceRefresh { loadingApps.insert(app.id) }
        
        do {
            let thumbnails = try await WindowCaptureService.captureThumbnails(for: app)
            // Initial fetch: we can rely on Z-Order implicitly or set times
            let sortedIDs = WindowDetectionService.getSortedWindowIDs(for: app.processIdentifier)
            
            // Assign times based on Z-Order for initial consistency
            var processedThumbnails = thumbnails
            let baseTime = Date()
            for i in 0..<processedThumbnails.count {
                let t = processedThumbnails[i]
                if let rank = sortedIDs.firstIndex(of: t.id) {
                    processedThumbnails[i].lastAccessed = baseTime.addingTimeInterval(-Double(rank) * 0.1)
                }
            }
            
            updateThumbnailsList(for: app.id, thumbnails: processedThumbnails, animated: false)
        } catch {
            updateThumbnailsList(for: app.id, thumbnails: [], animated: false)
        }
        
        loadingApps.remove(app.id)
        if !isInitialLoadComplete && loadingApps.isEmpty {
            isInitialLoadComplete = true
        }
    }
    
    // MARK: - Centralized State Update
    
    @MainActor
    private func updateThumbnailsList(for appID: String, thumbnails: [WindowThumbnail], animated: Bool) {
        var sorted = thumbnails
        
        // Only sort by lastAccessed if the setting is enabled
        if sortByLastAccessed {
            sorted.sort { lhs, rhs in
                return lhs.lastAccessed > rhs.lastAccessed
            }
        }
        
        if animated {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                self.windowThumbnails[appID] = sorted
                self.recalculateMaxThumbnails()
            }
        } else {
            self.windowThumbnails[appID] = sorted
            self.recalculateMaxThumbnails()
        }
        
        // Sync hoveredThumbnail if it was updated (e.g., after tiling)
        if let currentHovered = hoveredThumbnail,
           let updatedThumbnail = sorted.first(where: { $0.id == currentHovered.id }) {
            // Only update if frame or image changed
            if currentHovered.windowFrame != updatedThumbnail.windowFrame ||
               currentHovered.image !== updatedThumbnail.image {
                self.hoveredThumbnail = updatedThumbnail
            }
        }
        
        Task {
            await ThumbnailCacheService.shared.saveThumbnails(for: appID, thumbnails: sorted)
        }
    }
    
    // MARK: - User Actions
    
    func focusWindow(windowID: CGWindowID) {
        guard let thumbnail = findThumbnail(windowID: windowID) else { return }
        
        // 1. Immediate State Update
        updateAccessTime(for: thumbnail.processID, windowID: windowID)
        
        Task.detached {
            // 2. Perform Action
            await WindowFocusService.focusWindow(windowID: windowID, thumbnail: thumbnail)
            
            // 3. Refresh Content (Image/Frame)
            // We force a refresh to ensure we capture the focused state/shadows/etc
            // But we do NOT change the order based on Z-Order anymore, purely on the updateAccessTime call above.
            await MainActor.run {
                if let app = self.runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                     Task { await self.refreshThumbnailsAnimated(for: NSRunningApplication(processIdentifier: app.processIdentifier)!, forceRefresh: true) }
                }
            }
        }
    }
    
    func tileWindow(windowID: CGWindowID, position: WindowTilingPosition, targetScreen: NSScreen? = nil) {
        guard let thumbnail = findThumbnail(windowID: windowID) else { return }
        
        // 1. Immediate State Update
        updateAccessTime(for: thumbnail.processID, windowID: windowID)
        
        Task.detached {
            // 2. Perform Action
            await WindowTilingService.tileWindow(windowID: windowID, thumbnail: thumbnail, position: position, targetScreen: targetScreen)
            
            await MainActor.run {
                if let app = self.runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                    // 3. Wait for animation/frame update
                    Task {
                        for _ in 1...3 {
                            try? await Task.sleep(nanoseconds: UInt64(0.5 * 1_000_000_000)) // 0.5s intervals
                            
                            // Force refresh the image content
                            // The order is already guaranteed by step 1
                            await self.refreshThumbnailsAnimated(for: NSRunningApplication(processIdentifier: app.processIdentifier)!, forceRefresh: true)
                        }
                    }
                }
            }
        }
    }
    
    func closeWindow(windowID: CGWindowID) {
        guard let thumbnail = findThumbnail(windowID: windowID) else { return }
        
        // Optimistic removal
        if let app = runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
            var list = windowThumbnails[app.id] ?? []
            list.removeAll { $0.id == windowID }
            updateThumbnailsList(for: app.id, thumbnails: list, animated: true)
        }
        
        Task.detached {
            await WindowFocusService.closeWindow(windowID: windowID, thumbnail: thumbnail)
            try? await Task.sleep(nanoseconds: 500_000_000)
            
            await MainActor.run {
                if let app = self.runningApps.first(where: { $0.processIdentifier == thumbnail.processID }) {
                    Task { await self.refreshThumbnailsAnimated(for: NSRunningApplication(processIdentifier: app.processIdentifier)!) }
                }
            }
        }
    }
    
    // MARK: - Internal Helpers
    
    private func findThumbnail(windowID: CGWindowID) -> WindowThumbnail? {
        for (_, thumbnails) in windowThumbnails {
            if let thumbnail = thumbnails.first(where: { $0.id == windowID }) {
                return thumbnail
            }
        }
        return nil
    }
    
    private func updateAccessTime(for processID: pid_t, windowID: CGWindowID) {
        guard let app = runningApps.first(where: { $0.processIdentifier == processID }) else { return }
        
        // Update App
        if let index = runningApps.firstIndex(of: app) {
            var updatedApp = app
            updatedApp.lastAccessed = Date()
            runningApps[index] = updatedApp
            sortRunningApps()
        }
        
        // Update Window
        if var list = windowThumbnails[app.id],
           let index = list.firstIndex(where: { $0.id == windowID }) {
            
            var updatedThumbnail = list[index]
            updatedThumbnail.lastAccessed = Date()
            list[index] = updatedThumbnail
            
            // Push update immediately
            updateThumbnailsList(for: app.id, thumbnails: list, animated: true)
        }
    }
    
    private func sortRunningApps() {
        if sortByLastAccessed {
            runningApps.sort { $0.lastAccessed > $1.lastAccessed }
        } else {
            // Apply custom order if available
            let customOrder = AppSettings.shared.customAppOrder
            if !customOrder.isEmpty {
                runningApps.sort { app1, app2 in
                    let index1 = customOrder.firstIndex(of: app1.id) ?? Int.max
                    let index2 = customOrder.firstIndex(of: app2.id) ?? Int.max
                    return index1 < index2
                }
            }
        }
    }
    
    // MARK: - Drag and Drop Reordering
    
    @MainActor
    func moveApp(from source: IndexSet, to destination: Int) {
        // Only allow manual reordering when sortByLastAccessed is disabled
        guard !sortByLastAccessed else { return }
        
        runningApps.move(fromOffsets: source, toOffset: destination)
        
        // Save the new order
        let newOrder = runningApps.map { $0.id }
        AppSettings.shared.customAppOrder = newOrder
    }
    
    @MainActor
    func moveApp(fromId: String, toId: String) {
        // Only allow manual reordering when sortByLastAccessed is disabled
        guard !sortByLastAccessed else { return }
        
        guard let fromIndex = runningApps.firstIndex(where: { $0.id == fromId }),
              let toIndex = runningApps.firstIndex(where: { $0.id == toId }) else { return }
        
        let app = runningApps.remove(at: fromIndex)
        let adjustedIndex = fromIndex < toIndex ? toIndex : toIndex
        runningApps.insert(app, at: adjustedIndex)
        
        // Save the new order
        let newOrder = runningApps.map { $0.id }
        AppSettings.shared.customAppOrder = newOrder
    }
}
