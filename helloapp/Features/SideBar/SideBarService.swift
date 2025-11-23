//
//  SideBarService.swift
//  helloapp
//
//  Created by Buddy on 19/11/25.
//

import AppKit
import Combine
import SwiftUI

class SideBarService: ObservableObject {
    @Published var isVisible: Bool = false
    
    private var checkTimer: Timer?
    private var isIntroAnimationActive = false
    
    // Config
    enum SideBarPosition: String, CaseIterable, Identifiable {
        case left = "Left"
        case right = "Right"
        
        var id: String { rawValue }
    }
    
    @Published var position: SideBarPosition = .left {
        didSet {
            UserDefaults.standard.set(position.rawValue, forKey: "SideBarPosition")
        }
    }
    private let edgeThreshold: CGFloat = 5.0
    var windowFrame: NSRect = .zero
    
    init() {
        if let savedPosition = UserDefaults.standard.string(forKey: "SideBarPosition"),
           let loadedPosition = SideBarPosition(rawValue: savedPosition) {
            self.position = loadedPosition
        }
        // Monitoring will be started after intro animation
    }
    
    func playIntroAnimation() {
        // Ensure any existing monitoring is stopped
        stopMonitoring()
        isIntroAnimationActive = true
        
        // Show the UI
        DispatchQueue.main.async {
            self.isVisible = true
            
            // Keep visible for 1.5 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.isVisible = false
                
                // Wait for hide animation to complete before enabling monitoring
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.isIntroAnimationActive = false
                    self.startMonitoring()
                }
            }
        }
    }
    
    func startMonitoring() {
        // We use a polling timer because:
        // 1. Mouse events might be missed if the app is backgrounded and permissions aren't perfect (though we ask for them).
        // 2. It simplifies the "hover vs edge" logic significantly compared to state machines on event streams.
        checkTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.checkMousePosition()
        }
    }
    
    func stopMonitoring() {
        checkTimer?.invalidate()
        checkTimer = nil
    }
    
    private func checkMousePosition() {
        let mouseLocation = NSEvent.mouseLocation
        
        // We assume the app lives on the main screen or the screen containing the mouse
        // For simplicity, let's find the screen that contains the mouse or default to main
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) ?? NSScreen.main else { return }
        
        // Check if mouse is at the correct edge of THIS screen
        let isAtEdge: Bool
        switch position {
        case .left:
            isAtEdge = mouseLocation.x <= screen.frame.minX + edgeThreshold
        case .right:
            isAtEdge = mouseLocation.x >= screen.frame.maxX - edgeThreshold
        }
        
        // Check if mouse is inside the window
        // We add a buffer to keep it open if the user is just slightly outside
        let safeWindowFrame = windowFrame.insetBy(dx: -10, dy: -10)
        let isInWindow = NSMouseInRect(mouseLocation, safeWindowFrame, false)
        
        let shouldBeVisible = isAtEdge || isInWindow
        
        if shouldBeVisible != isVisible {
            if !shouldBeVisible {
                // Debounce hiding to prevent flickering
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                    guard let self = self else { return }
                    // Re-check
                    let currentMouse = NSEvent.mouseLocation
                    let currentIsInWindow = NSMouseInRect(currentMouse, self.windowFrame.insetBy(dx: -10, dy: -10), false)
                    
                    let currentIsAtEdge: Bool
                    switch self.position {
                    case .left:
                        currentIsAtEdge = currentMouse.x <= screen.frame.minX + self.edgeThreshold
                    case .right:
                        currentIsAtEdge = currentMouse.x >= screen.frame.maxX - self.edgeThreshold
                    }
                    
                    if !currentIsInWindow && !currentIsAtEdge {
                         DispatchQueue.main.async {
                            self.isVisible = false
                        }
                    }
                }
            } else {
                DispatchQueue.main.async {
                    self.isVisible = true
                }
            }
        }
    }
}

