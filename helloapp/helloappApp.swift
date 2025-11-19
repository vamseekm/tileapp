//
//  helloappApp.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import SwiftUI
import AppKit

@main
struct helloappApp: App {
    @StateObject private var permissionsService = PermissionsService.shared
    
    init() {
        // Terminate other instances of the app
        if let bundleID = Bundle.main.bundleIdentifier {
            let otherApps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            let currentApp = NSRunningApplication.current
            
            for app in otherApps {
                if app.processIdentifier != currentApp.processIdentifier {
                    app.terminate()
                }
            }
        }
    }
    
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(permissionsService)
        }
        // We handle window styling manually to switch between modes
        .windowStyle(.hiddenTitleBar) 
        .defaultSize(width: 600, height: 800)
        
        WindowGroup(id: "settings") {
            SettingsView()
                .onAppear {
                    // Ensure settings window is front and center
                    NSRunningApplication.current.activate(options: .activateAllWindows)
                }
        }
        .windowResizability(.contentSize)
        
        MenuBarExtra("HelloApp", systemImage: "square.stack.3d.up") {
            MenuBarContent()
        }
    }
}

struct RootView: View {
    @EnvironmentObject var permissionsService: PermissionsService
    @Environment(\.openWindow) var openWindow
    
    var body: some View {
        Group {
            if permissionsService.allPermissionsGranted {
                ContentView()
                    .background { TransparentBackground() }
                    .background {
                        WindowAccessor { window in
                            WindowConfigurator.configureWindowForApp(window)
                        }
                    }
            } else {
                PermissionCheckView()
                    .background {
                        WindowAccessor { window in
                            WindowConfigurator.configureWindowForPermissions(window)
                        }
                    }
            }
        }
    }
}

struct MenuBarContent: View {
    @Environment(\.openWindow) var openWindow
    
    var body: some View {
        Button("Settings...") {
            openWindow(id: "settings")
            NSRunningApplication.current.activate(options: .activateAllWindows)
        }
        .keyboardShortcut(",")
        
        Divider()
        
        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
