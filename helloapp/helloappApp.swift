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
    
    var body: some Scene {
        WindowGroup {
            if permissionsService.allPermissionsGranted {
                ContentView()
                    .background(TransparentBackground())
                    .onAppear {
                        configureWindowForApp()
                    }
            } else {
                PermissionCheckView()
                    .onAppear {
                        configureWindowForPermissions()
                    }
            }
        }
        // We handle window styling manually to switch between modes
        .windowStyle(.hiddenTitleBar) 
        .defaultSize(width: 600, height: 800)
    }
    
    func configureWindowForApp() {
        // Set activation policy to accessory to prevent focus stealing
        NSApp.setActivationPolicy(.accessory)
        
        // Give a slight delay to ensure window is ready
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                // Make window transparent and borderless
                window.styleMask = [.borderless, .fullSizeContentView, .nonactivatingPanel]
                window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
                window.isOpaque = false
                window.backgroundColor = .clear
                window.hasShadow = true
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                
                // Keep window always on top
                window.level = .floating
                
                // Position window: left horizontally, center vertically
                if let screen = NSScreen.main {
                    let screenFrame = screen.visibleFrame
                    let windowHeight = window.frame.height
                    
                    // Left aligned horizontally
                    let x = screenFrame.minX
                    // Center aligned vertically
                    let y = screenFrame.midY - (windowHeight / 2)
                    
                    window.setFrameOrigin(NSPoint(x: x, y: y))
                    // Ensure size is correct (optional, but good practice)
                    // window.setContentSize(NSSize(width: 600, height: 800))
                }
                
                // Enable clicking through transparent parts if needed, 
                // but since we have a background(TransparentBackground), we might want clicks.
                // standard behavior is fine.
            }
        }
    }
    
    func configureWindowForPermissions() {
        // Set activation policy to regular so user can interact with permissions dialog normally
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        DispatchQueue.main.async {
            if let window = NSApplication.shared.windows.first {
                // Restore standard window appearance
                window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
                window.isOpaque = true
                window.backgroundColor = NSColor.windowBackgroundColor
                window.hasShadow = true
                window.titlebarAppearsTransparent = false
                window.titleVisibility = .visible
                window.title = "Permissions Required"
                
                // Reset level
                window.level = .normal
                
                // Center the window
                window.center()
                
                // Set a reasonable size for the permission window
                window.setContentSize(NSSize(width: 500, height: 400))
            }
        }
    }
}

struct TransparentBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}
