//
//  helloappApp.swift
//  helloapp
//
//  Main application entry point. Defines the App struct, window groups,
//  menu bar extra, and injects environment objects.
//

import SwiftUI
import AppKit

@main
struct helloappApp: App {
    @StateObject private var permissionsService = PermissionsService.shared
    @StateObject private var sideBarService = SideBarService()
    
    init() {
        // Terminate other instances of the app
        AppUtilities.terminateOtherInstances()
    }
    
    var body: some Scene {
        WindowGroup {
            RootView()
                // RootView creates its own Coordinator which observes PermissionsService.
                // But we can also pass permissionsService if needed by legacy views.
                .environmentObject(permissionsService)
                .environmentObject(sideBarService)
        }
        // We handle window styling manually to switch between modes
        .windowStyle(.hiddenTitleBar) 
        .defaultSize(width: 600, height: 800)
        
        Window("Settings", id: "settings") {
            SettingsView()
                .onAppear {
                    // Ensure settings window is front and center
                    NSRunningApplication.current.activate(options: .activateAllWindows)
                }
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        
        MenuBarExtra("HelloApp", systemImage: "square.stack.3d.up") {
            MenuBarContent()
                .environmentObject(sideBarService)
        }
    }
}

struct MenuBarContent: View {
    @Environment(\.openWindow) var openWindow
    @EnvironmentObject var sideBarService: SideBarService
    
    var body: some View {
        Button(sideBarService.position == .left ? "Move to right" : "Move to left") {
            sideBarService.togglePosition()
        }
        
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
