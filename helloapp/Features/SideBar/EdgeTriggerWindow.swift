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
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = false
        self.level = .floating // Above normal windows
        self.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        self.ignoresMouseEvents = false // Must receive mouse events
        
        self.contentView = NSView()
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.backgroundColor = NSColor.systemGray.withAlphaComponent(0.5).cgColor
        
        updateFrame()
        
        // Listen for display changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }
    
    @objc private func screenParametersDidChange() {
        updateFrame()
    }
    
    func updateFrame() {
        guard let screen = NSScreen.main else { return }
        
        let width: CGFloat = 6
        let height: CGFloat = screen.frame.height * 0.6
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
        // We want the window to have full rounded corners (pill shape).
        
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.cornerRadius = width / 2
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
        updateFrame()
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
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .assumeInside],
            owner: self,
            userInfo: nil
        )
        
        contentView.addTrackingArea(area)
        self.trackingArea = area
        
        // Manually check if mouse is already inside
        if let window = self.contentView?.window {
            let mouseLocation = window.mouseLocationOutsideOfEventStream
            let convertedLocation = contentView.convert(mouseLocation, from: nil)
            if contentView.bounds.contains(convertedLocation) {
                self.checkTrigger()
            }
        }
    }
    
    override func mouseEntered(with event: NSEvent) {
        checkTrigger()
    }
    
    override func mouseMoved(with event: NSEvent) {
        checkTrigger()
    }
    
    private func checkTrigger() {
        // Trigger visibility in service with a delay
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self = self else { return }
            
            // Robust check: Is the mouse near the active edge?
            // We check proximity to the screen edge rather than just "inside the window frame"
            // because fast movements or exact edge pixels might be tricky with simple bounds checks.
            let location = NSEvent.mouseLocation
            guard let screen = self.screen ?? NSScreen.main else { return }
            
            let edgeThreshold: CGFloat = 20.0 // Allow some slop
            var isAtEdge = false
            
            switch self.sideBarService.position {
            case .left:
                isAtEdge = location.x <= (screen.frame.minX + edgeThreshold)
            case .right:
                isAtEdge = location.x >= (screen.frame.maxX - edgeThreshold)
            }
            
            // Also check vertical bounds to ensure we are roughly over the trigger area
            let verticalPadding: CGFloat = 50.0 // Allow being slightly above/below the visual pill
            let isVerticallyAligned = location.y >= (self.frame.minY - verticalPadding) &&
                                      location.y <= (self.frame.maxY + verticalPadding)
            
            if isAtEdge && isVerticallyAligned {
                self.sideBarService.showSideBar()
            }
        }
    }
    
    // We don't need mouseExited because the main sidebar window handles its own "keep alive" logic
    // via onHover. This trigger just "wakes it up".
}


