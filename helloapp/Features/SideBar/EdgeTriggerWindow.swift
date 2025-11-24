//
//  EdgeTriggerWindow.swift
//  helloapp
//
//  Created by Buddy on 19/11/25.
//

import AppKit
import SwiftUI

class EdgeTriggerWindow: NSWindow {
    private var trackingArea: NSTrackingArea?
    private let sideBarService: SideBarService
    
    init(sideBarService: SideBarService) {
        self.sideBarService = sideBarService
        
        // Create a borderless, transparent window
        super.init(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        // Use system accent color or high contrast color based on appearance
        // Using systemGray provides decent contrast in both light/dark modes without being too distracting,
        // or we can use a semantic color like separatorColor or quaternaryLabelColor.
        self.backgroundColor = NSColor.systemGray.withAlphaComponent(0.5)
        self.isOpaque = false
        self.hasShadow = false
        self.level = .floating // Above normal windows
        self.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        self.ignoresMouseEvents = false // Must receive mouse events
        
        self.contentView = NSView()
        
        updateFrame()
    }
    
    func updateFrame() {
        guard let screen = NSScreen.main else { return }
        
        let width: CGFloat = 6
        let height: CGFloat = 300 // Taller hit area
        let x: CGFloat
        
        switch sideBarService.position {
        case .left:
            x = screen.frame.minX
        case .right:
            x = screen.frame.maxX - width
        }
        
        // Vertically centered
        let y = screen.frame.midY - (height / 2)
        
        self.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
        
        // Rounded corners logic
        // We want the side touching the screen edge to be flat, and the inner side to be rounded.
        // Since maskedCorners is a CALayer property, we can use it here.
        
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.cornerRadius = width
        
        if #available(macOS 11.0, *) {
            switch sideBarService.position {
            case .left:
                // Flat left side, rounded right side
                self.contentView?.layer?.maskedCorners = [.layerMaxXMinYCorner, .layerMaxXMaxYCorner]
            case .right:
                // Flat right side, rounded left side
                self.contentView?.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
            }
        } else {
            // Fallback for older macOS if needed, though 11.0+ is standard for modern apps
            self.contentView?.layer?.cornerRadius = width / 2
        }
        
        self.contentView?.layer?.masksToBounds = true
        
        updateTrackingArea()
    }
    
    // ... existing code ...
    
    func hide() {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().alphaValue = 0
        })
    }
    
    func show() {
        self.alphaValue = 0
        self.orderFront(nil)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.animator().alphaValue = 1.0
        })
    }
    
    private func updateTrackingArea() {
        guard let contentView = self.contentView else { return }
        
        if let existing = trackingArea {
            contentView.removeTrackingArea(existing)
        }
        
        let area = NSTrackingArea(
            rect: contentView.bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .assumeInside],
            owner: self,
            userInfo: nil
        )
        
        contentView.addTrackingArea(area)
        self.trackingArea = area
    }
    
    override func mouseEntered(with event: NSEvent) {
        // Trigger visibility in service with a delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self = self else { return }
            // Verify mouse is still in the tracking area
            // We use NSEvent.mouseLocation which is in screen coordinates
            let location = NSEvent.mouseLocation
            if self.frame.contains(location) {
                self.sideBarService.showSideBar()
            }
        }
    }
    
    // We don't need mouseExited because the main sidebar window handles its own "keep alive" logic
    // via onHover. This trigger just "wakes it up".
}

