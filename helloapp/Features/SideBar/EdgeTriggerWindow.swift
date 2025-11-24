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
        
        self.backgroundColor = .clear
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
        
        let width: CGFloat = 3 // Slightly wider than 1px to be easier to hit
        let height = screen.frame.height
        let x: CGFloat
        
        switch sideBarService.position {
        case .left:
            x = screen.frame.minX
        case .right:
            x = screen.frame.maxX - width
        }
        
        self.setFrame(NSRect(x: x, y: screen.frame.minY, width: width, height: height), display: true)
        updateTrackingArea()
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
            let location = self.mouseLocationOutsideOfEventStream
            if self.frame.contains(location) {
                self.sideBarService.showSideBar()
            }
        }
    }
    
    // We don't need mouseExited because the main sidebar window handles its own "keep alive" logic
    // via onHover. This trigger just "wakes it up".
}

