//
//  WindowTilingService.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import ApplicationServices

enum WindowTilingPosition {
    case left, right
    case topHalf, bottomHalf
    case topLeft, topRight
    case bottomLeft, bottomRight
    case fullScreen
}

struct WindowTilingService {
    
    static func tileWindow(windowID: CGWindowID, thumbnail: WindowThumbnail, position: WindowTilingPosition, targetScreen: NSScreen? = nil) async {
        print("WindowTilingService: Tiling window ID: \(windowID) to \(position)")
        
        // 1. Find the window
        guard let window = await AXWindowUtils.findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
            print("WindowTilingService: Could not find window to tile")
            return
        }
        
        // 2. Determine Screen
        // Use provided target screen, or find screen containing window center, or fallback to main/first
        let screen: NSScreen
        if let target = targetScreen {
            screen = target
        } else {
            let windowCenter = CGPoint(x: thumbnail.windowFrame.midX, y: thumbnail.windowFrame.midY)
            screen = NSScreen.screens.first { $0.frame.contains(windowCenter) } ?? NSScreen.main ?? NSScreen.screens[0]
        }
        let visibleFrame = screen.visibleFrame
        
        // 3. Calculate new frame (Cocoa coordinates)
        var newFrame = CGRect.zero
        
        switch position {
        case .left:
            newFrame = CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: visibleFrame.width / 2, height: visibleFrame.height)
        case .right:
            newFrame = CGRect(x: visibleFrame.minX + visibleFrame.width / 2, y: visibleFrame.minY, width: visibleFrame.width / 2, height: visibleFrame.height)
        case .topHalf:
            newFrame = CGRect(x: visibleFrame.minX, y: visibleFrame.minY + visibleFrame.height / 2, width: visibleFrame.width, height: visibleFrame.height / 2)
        case .bottomHalf:
            newFrame = CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: visibleFrame.width, height: visibleFrame.height / 2)
        case .topLeft:
            newFrame = CGRect(x: visibleFrame.minX, y: visibleFrame.minY + visibleFrame.height / 2, width: visibleFrame.width / 2, height: visibleFrame.height / 2)
        case .topRight:
            newFrame = CGRect(x: visibleFrame.minX + visibleFrame.width / 2, y: visibleFrame.minY + visibleFrame.height / 2, width: visibleFrame.width / 2, height: visibleFrame.height / 2)
        case .bottomLeft:
            newFrame = CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: visibleFrame.width / 2, height: visibleFrame.height / 2)
        case .bottomRight:
            newFrame = CGRect(x: visibleFrame.minX + visibleFrame.width / 2, y: visibleFrame.minY, width: visibleFrame.width / 2, height: visibleFrame.height / 2)
        case .fullScreen:
            newFrame = visibleFrame
        }
        
        // Round to nearest pixel
        newFrame = CGRect(
            x: round(newFrame.origin.x),
            y: round(newFrame.origin.y),
            width: round(newFrame.width),
            height: round(newFrame.height)
        )
        
        // 4. Convert to AX coordinates
        let primaryScreenHeight = NSScreen.screens[0].frame.height
        let axY = primaryScreenHeight - (newFrame.origin.y + newFrame.height)
        let axOrigin = CGPoint(x: newFrame.origin.x, y: axY)
        let axSize = newFrame.size
        let targetRect = CGRect(origin: axOrigin, size: axSize)
        
        // 5. Apply Changes (Rectangle Strategy)
        var position = axOrigin
        var size = axSize
        
        if let positionValue = AXValueCreate(.cgPoint, &position),
           let sizeValue = AXValueCreate(.cgSize, &size) {
            
            // 5a. Un-maximize / Un-fullscreen
            var fullScreenRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(window, "AXFullScreen" as CFString, &fullScreenRef) == .success,
               let fullScreen = fullScreenRef as? Bool, fullScreen {
                print("WindowTilingService: Window is in native fullscreen, exiting...")
                AXUIElementSetAttributeValue(window, "AXFullScreen" as CFString, kCFBooleanFalse)
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            
            // 5b. Handle AXEnhancedUserInterface
            // Rectangle disables this before moving/resizing to prevent animations/constraints
            var enhancedUI: Bool? = nil
            let appElement = AXUIElementCreateApplication(thumbnail.processID)
            if let currentEnhancedUI = AXWindowUtils.getEnhancedUserInterface(appElement: appElement) {
                enhancedUI = currentEnhancedUI
                if currentEnhancedUI {
                    print("WindowTilingService: Disabling AXEnhancedUserInterface")
                    AXWindowUtils.setEnhancedUserInterface(appElement: appElement, value: false)
                }
            }
            
            // 5c. Apply Frame Strategy: Size -> Position -> Size
            // Rectangle does this to handle different displays and constraints better
            print("WindowTilingService: Applying Rectangle Strategy (Size -> Position -> Size)")
            
            for i in 0..<3 {
                // 1. Size
                AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
                
                // 2. Position
                AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
                
                // 3. Size (again, to enforce)
                AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
                
                try? await Task.sleep(nanoseconds: 20_000_000)
                
                // Check if close enough
                if let currentFrame = AXWindowUtils.getWindowFrame(from: window) {
                    let diff = AXWindowUtils.calculateFrameDifference(currentFrame, targetRect)
                    if diff < 20 {
                        print("WindowTilingService: Strategy Successful on iter \(i)")
                        break
                    }
                }
            }
            
            // 5d. Restore AXEnhancedUserInterface
            if let originalEnhancedUI = enhancedUI, originalEnhancedUI {
                print("WindowTilingService: Restoring AXEnhancedUserInterface")
                AXWindowUtils.setEnhancedUserInterface(appElement: appElement, value: true)
            }
            
            // Ensure it's focused
            try? await Task.sleep(nanoseconds: 100_000_000)
            await WindowFocusService.focusWindow(window, processID: thumbnail.processID)
        }
    }
}
