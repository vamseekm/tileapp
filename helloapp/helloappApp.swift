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
    var body: some Scene {
        WindowGroup {
            ContentView()
                .background(TransparentBackground())
                .onAppear {
                    configureWindow()
                }
        }
        .windowStyle(.plain)
        .defaultSize(width: 600, height: 800)
    }
    
    func configureWindow() {
        if let window = NSApplication.shared.windows.first {
            // Make window transparent
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.titlebarAppearsTransparent = true
            window.styleMask.insert(.fullSizeContentView)
            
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
