//
//  EdgeTriggerWindow.swift
//  helloapp
//
//  Created by Buddy on 19/11/25.
//
//  An invisible NSPanel that sits at the screen edge. When the mouse
//  enters the trigger zone, it signals SideBarService to show the sidebar.
//

import AppKit
import SwiftUI

final class EdgeTriggerWindow: NSPanel {
    private var trackingArea: NSTrackingArea?
    private weak var sideBarService: SideBarService?
    private weak var targetScreen: NSScreen?
    private var pendingTriggerWorkItem: DispatchWorkItem?

    private enum Constants {
        static let width: CGFloat = 10
        static let edgeThreshold: CGFloat = 20.0
        static let verticalPadding: CGFloat = 50.0
        static let animationDuration: TimeInterval = 0.2
    }
    
    init(sideBarService: SideBarService, screen: NSScreen) {
        self.sideBarService = sideBarService
        self.targetScreen = screen
        
        // Create a borderless, transparent panel
        // We use .nonactivatingPanel to prevent it from stealing focus and to silence the console warning
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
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
        self.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
        self.isFloatingPanel = true
        self.worksWhenModal = true
        self.ignoresMouseEvents = false // Must receive mouse events for tracking area
        
        self.contentView = NSView()
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.backgroundColor = NSColor.systemGray.withAlphaComponent(0.5).cgColor
        
        updateFrame()
        
        // Removed: NotificationCenter observer for didChangeScreenParametersNotification.
        // We now rely on SideBarService to manage lifecycle on screen changes.
    }
    
    override func close() {
        if let trackingArea = trackingArea {
            contentView?.removeTrackingArea(trackingArea)
        }
        trackingArea = nil
        super.close()
    }
    
    func updateFrame() {
        guard let screen = targetScreen, let sideBarService = sideBarService else { return }
        
        // Safety check: Ensure the screen is still valid and in the list of connected screens
        // Accessing frame of a disconnected screen can be problematic
        guard NSScreen.screens.contains(screen) else {
            return
        }
        
        let height: CGFloat = screen.frame.height * 0.6
        let x: CGFloat
        
        switch sideBarService.position {
        case .left:
            x = screen.frame.minX - Constants.width/2
        case .right:
            x = screen.frame.maxX - Constants.width/2
        }
        
        // Vertically centered
        let y = screen.frame.midY - (height / 2)
        
        self.setFrame(NSRect(x: x, y: y, width: Constants.width, height: height), display: true)
        
        // Rounded corners logic
        // We want the window to have full rounded corners (pill shape).
        
        self.contentView?.wantsLayer = true
        self.contentView?.layer?.cornerRadius = Constants.width / 3
        self.contentView?.layer?.masksToBounds = true
        
        updateTrackingArea()
    }
    
    // ... existing code ...
    
    func hide() {
        // Cancel any pending trigger to prevent race conditions
        pendingTriggerWorkItem?.cancel()
        pendingTriggerWorkItem = nil

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = Constants.animationDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            self.animator().alphaValue = 0
        })
    }
    
    func show() {
        updateFrame()
        self.alphaValue = 0
        self.orderFront(nil)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = Constants.animationDuration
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
                self.scheduleTriggerCheck()
            }
        }
    }
    
    override func mouseEntered(with event: NSEvent) {
        scheduleTriggerCheck()
    }

    override func mouseMoved(with event: NSEvent) {
        scheduleTriggerCheck()
    }

    override func mouseExited(with event: NSEvent) {
        // Cancel pending trigger when mouse leaves - prevents race conditions
        pendingTriggerWorkItem?.cancel()
        pendingTriggerWorkItem = nil
    }

    private func scheduleTriggerCheck() {
        // Cancel any existing pending trigger
        pendingTriggerWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            self?.performTriggerCheck()
        }

        pendingTriggerWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: workItem)
    }

    private func performTriggerCheck() {
        // Robust check: Is the mouse near the active edge?
        let location = NSEvent.mouseLocation
        guard let screen = self.targetScreen else { return }

        // Safety check: Ensure screen is still valid
        if !NSScreen.screens.contains(screen) { return }

        var isAtEdge = false

        guard let sideBarService = self.sideBarService else { return }

        switch sideBarService.position {
        case .left:
            isAtEdge = location.x <= (screen.frame.minX + Constants.edgeThreshold)
        case .right:
            isAtEdge = location.x >= (screen.frame.maxX - Constants.edgeThreshold)
        }

        // Also check vertical bounds to ensure we are roughly over the trigger area
        let isVerticallyAligned = location.y >= (self.frame.minY - Constants.verticalPadding) &&
                                  location.y <= (self.frame.maxY + Constants.verticalPadding)

        if isAtEdge && isVerticallyAligned {
            sideBarService.showSideBar(on: screen)
        }
    }
}


