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
    
    // Track when a refresh is in progress to prevent multiple size updates
    @Published var isRefreshing = false
    
    func fetchRunningApps() {
        isRefreshing = true
        
        let workspace = NSWorkspace.shared
        let runningApps = workspace.runningApplications
        
        let apps = runningApps
            .filter { $0.activationPolicy == .regular }
            .map { app in
                RunningApp(
                    id: app.bundleIdentifier ?? UUID().uuidString,
                    name: app.localizedName ?? "Unknown",
                    bundleIdentifier: app.bundleIdentifier ?? "",
                    icon: app.icon,
                    processIdentifier: app.processIdentifier
                )
            }
            .filter { app in
                WindowDetectionService.hasWindows(processID: app.processIdentifier)
            }
            .sorted { $0.name < $1.name }
        
        // Get IDs of apps that will remain after update
        let newAppIDs = Set(apps.map { $0.id })
        let currentAppIDs = Set(self.runningApps.map { $0.id })
        
        // Remove thumbnails for apps that are no longer running or no longer have windows
        let removedAppIDs = currentAppIDs.subtracting(newAppIDs)
        for appID in removedAppIDs {
            windowThumbnails.removeValue(forKey: appID)
            loadingApps.remove(appID)
        }
        
        // Update the apps list
        self.runningApps = apps
        
        // Fetch thumbnails for all apps (this will update existing thumbnails and add new ones)
        let appCount = apps.count
        
        if appCount == 0 {
            isRefreshing = false
            return
        }
        
        // Use TaskGroup to track all thumbnail fetches
        Task { @MainActor in
            await withTaskGroup(of: Void.self) { group in
                for app in apps {
                    group.addTask {
                        await self.fetchWindowThumbnailsAsync(for: app)
                    }
                }
            }
            
            // All thumbnails loaded, mark refresh as complete after a short delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                self.isRefreshing = false
            }
        }
    }
    
    func fetchWindowThumbnails(for app: RunningApp) {
        Task { @MainActor in
            loadingApps.insert(app.id)
        }
        
        Task {
            await fetchWindowThumbnailsAsync(for: app)
        }
    }
    
    @MainActor
    private func fetchWindowThumbnailsAsync(for app: RunningApp) async {
        loadingApps.insert(app.id)
        
        do {
            let thumbnails = try await WindowCaptureService.captureThumbnails(for: app)
            self.windowThumbnails[app.id] = thumbnails
            self.loadingApps.remove(app.id)
        } catch {
            self.windowThumbnails[app.id] = []
            self.loadingApps.remove(app.id)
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
            AppIconView(icon: app.icon)
            
            if isLoading {
                ProgressView()
                    .frame(width: 100, height: 60)
            } else if let thumbnails = thumbnails, !thumbnails.isEmpty {
                ThumbnailGridView(thumbnails: thumbnails, onThumbnailClick: onThumbnailClick)
            } else {
                Text("No windows")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(height: 80)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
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
        } else {
            Image(systemName: "app.fill")
                .frame(width: 48, height: 48)
                .foregroundColor(.gray)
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
            }
        }
        .frame(height: 80)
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
                .frame(width: 120, height: 80)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color.white.opacity(0.8), lineWidth: 2)
                )
                .shadow(radius: 2)
        }
        .buttonStyle(.plain)
    }
}

struct ContentView: View {
    @StateObject private var viewModel = RunningAppsViewModel()
    @State private var windowSizeUpdateTask: DispatchWorkItem?
    
    var body: some View {
        ScrollView(showsIndicators: false) {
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
                }
            }
            .padding(8)
        }
        .background(Color.clear)
        .overlay(alignment: .topTrailing) {
            RefreshButton {
                viewModel.fetchRunningApps()
            }
        }
        .onAppear {
            setupWindow()
        }
        .onChange(of: viewModel.runningApps.count) { _, _ in
            // Only update if not refreshing (to avoid multiple updates during refresh)
            if !viewModel.isRefreshing {
                updateWindowSizeDelayed()
            }
        }
        .onChange(of: viewModel.loadingApps.count) { oldCount, newCount in
            // Only update when loading completes and refresh is done
            if newCount == 0 && !viewModel.isRefreshing {
                updateWindowSizeDelayed(delay: 0.3)
            }
        }
        .onChange(of: viewModel.isRefreshing) { wasRefreshing, isRefreshing in
            // When refresh completes, update window size once
            if wasRefreshing && !isRefreshing {
                updateWindowSizeDelayed(delay: 0.3)
            }
        }
    }
    
    private func setupWindow() {
        viewModel.fetchRunningApps()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            configureWindowLevel()
            updateWindowSize()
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
        
        let maxThumbnailCount = calculateMaxThumbnailCount()
        let size = WindowSizeCalculator.calculateSize(
            appCount: viewModel.runningApps.count,
            maxThumbnailCount: maxThumbnailCount,
            screenFrame: screen.visibleFrame
        )
        
        window.setFrame(
            NSRect(x: size.position.x, y: size.position.y, width: size.width, height: size.height),
            display: true,
            animate: true
        )
    }
    
    private func calculateMaxThumbnailCount() -> Int {
        var maxCount = 0
        for app in viewModel.runningApps {
            if let thumbnails = viewModel.windowThumbnails[app.id] {
                maxCount = max(maxCount, thumbnails.count)
            }
        }
        return maxCount
    }
    
    private func updateWindowSizeDelayed(delay: TimeInterval = 0.3) {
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

struct RefreshButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise")
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
                .cornerRadius(6)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
