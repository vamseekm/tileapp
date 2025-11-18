//
//  ContentView.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import SwiftUI
import AppKit
import Combine

class RunningAppsViewModel: ObservableObject {
    @Published var runningApps: [RunningApp] = []
    @Published var windowThumbnails: [String: [WindowThumbnail]] = [:]
    @Published var loadingApps: Set<String> = []
    @Published var maxThumbnailCount: Int = 0
    @Published var isInitialLoadComplete: Bool = false
    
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
        
        // Start polling loop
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
        var initialBatchLoaded = false
        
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
            
            initialBatchLoaded = true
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
    private func updateWindowThumbnailsAsync(for app: RunningApp, newWindowIDs: [CGWindowID]) async {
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
        WindowFocusService.focusWindow(windowID: windowID, thumbnail: thumbnail)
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

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            // Add negative padding to pull icon closer to edge if needed
            // But first, let's check the AppIconView itself.
            // It has no padding.
            // The ScrollView ignores safe area.
            
            // Let's try forcing alignment and zero padding more aggressively
            AppIconView(icon: app.icon)
                .padding(.leading, 0)
            
            Group {
                if isLoading {
                    ProgressView()
                        .frame(width: 100, height: 60)
                        .transition(.opacity)
                } else if let thumbnails = thumbnails, !thumbnails.isEmpty {
                    ThumbnailGridView(thumbnails: thumbnails, onThumbnailClick: onThumbnailClick)
                        .transition(.opacity)
                } else {
                    Text("No windows")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .frame(height: 80)
                        .transition(.opacity)
                }
            }
        }
        // .padding(.horizontal, 8) // Removed to reduce left padding
        // .padding(.leading, 4) // Removed
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading) // Ensure left alignment
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isLoading)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: thumbnails?.count)
    }
}

struct AppIconView: View {
    let icon: NSImage?
    
    var body: some View {
        if let icon = icon {
            Image(nsImage: icon)
            
                .resizable()
                .frame(width: 48, height: 48)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
        } else {
            Image(systemName: "app.fill")
                .frame(width: 48, height: 48)
                .foregroundColor(.gray)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.white.opacity(0.2), lineWidth: 1)
                )
        }
    }
}

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    
    var body: some View {
        HStack(spacing: 6) {
            ForEach(thumbnails) { thumbnail in
                ThumbnailButton(thumbnail: thumbnail, onThumbnailClick: onThumbnailClick)
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .frame(height: 80)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: thumbnails)
    }
}

struct ThumbnailButton: View {
    let thumbnail: WindowThumbnail
    let onThumbnailClick: (CGWindowID) -> Void
    
    var body: some View {
        Button(action: {
            onThumbnailClick(thumbnail.id)
        }) {
            Image(nsImage: thumbnail.image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(height: 80)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.white.opacity(0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

struct ContentView: View {
    @StateObject private var viewModel = RunningAppsViewModel()
    @State private var windowSizeUpdateTask: DispatchWorkItem?
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            if viewModel.isInitialLoadComplete {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(viewModel.runningApps) { app in
                        AppRowView(
                            app: app,
                            isLoading: viewModel.loadingApps.contains(app.id),
                            thumbnails: viewModel.windowThumbnails[app.id],
                            onThumbnailClick: { windowID in
                                print("Thumbnail clicked - Window ID: \(windowID)")
                                viewModel.focusWindow(windowID: windowID)
                            }
                        )
                        .transition(.opacity.combined(with: .move(edge: .leading)))
                    }
                    
                    // Quit Button
                    QuitButton {
                        NSApplication.shared.terminate(nil)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading) // Ensure VStack fills width and aligns left
                .padding(.vertical, 8) // Only vertical padding
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: viewModel.runningApps)
            }
        }
        .ignoresSafeArea()
        .background(Color.clear)
        .onAppear {
            setupWindow()
        }
        .onDisappear {
            viewModel.stopMonitoring()
        }
        .onChange(of: viewModel.isInitialLoadComplete) { isComplete in
            if isComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.runningApps.count) { _, _ in
            if viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.maxThumbnailCount) { _, _ in
            if viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.loadingApps.count) { oldCount, newCount in
            // Only update when loading completes
            if newCount == 0 && viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
    }
    
    private func setupWindow() {
        viewModel.startMonitoring()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            configureWindowLevel()
            // Don't update size here, wait for isInitialLoadComplete
        }
    }
    
    private func configureWindowLevel() {
        guard let window = NSApplication.shared.windows.first,
              let screen = NSScreen.main else { return }
        
        window.level = .floating
        
        let screenFrame = screen.visibleFrame
        let windowHeight = window.frame.height
        let x = screenFrame.minX
        let y = screenFrame.midY - (windowHeight / 2)
        window.setFrameOrigin(NSPoint(x: x, y: y))
    }
    
    private func updateWindowSize() {
        guard let window = NSApplication.shared.windows.first,
              let screen = NSScreen.main else { return }
        
        let size = WindowSizeCalculator.calculateSize(
            appCount: viewModel.runningApps.count,
            maxThumbnailCount: viewModel.maxThumbnailCount,
            screenFrame: screen.visibleFrame
        )
        
        window.setFrame(
            NSRect(x: size.position.x, y: size.position.y, width: size.width, height: size.height),
            display: true,
            animate: true
        )
    }
    
    private func updateWindowSizeDelayed(delay: TimeInterval = 0.1) {
        // Cancel any pending window size update
        windowSizeUpdateTask?.cancel()
        
        // Create a new work item
        let workItem = DispatchWorkItem {
            self.updateWindowSize()
        }
        
        windowSizeUpdateTask = workItem
        
        // Schedule the update with debounce
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }
}

struct QuitButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "power")
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
                .cornerRadius(6)
                .foregroundColor(.red)
        }
        .buttonStyle(.plain)
        .frame(width: 48) // Match icon width
        .padding(.bottom, 4)
    }
}

#Preview {
    ContentView()
}
