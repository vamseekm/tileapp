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
    
    static func tileWindow(windowID: CGWindowID, thumbnail: WindowThumbnail, position: WindowTilingPosition) async {
        print("WindowTilingService: Tiling window ID: \(windowID) to \(position)")
        
        // 1. Find the window
        guard let window = await AXWindowUtils.findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
            print("WindowTilingService: Could not find window to tile")
            return
        }
        
        // 2. Determine Screen
        let windowCenter = CGPoint(x: thumbnail.windowFrame.midX, y: thumbnail.windowFrame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(windowCenter) } ?? NSScreen.main ?? NSScreen.screens[0]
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
        
        // 4. Convert to AX coordinates
        // AX coordinates usually have (0,0) at the top-left of the primary screen.
        // Cocoa coordinates have (0,0) at the bottom-left of the primary screen.
        
        let primaryScreenHeight = NSScreen.screens[0].frame.height
        
        // AX Y = PrimaryScreenHeight - (Cocoa Y + Cocoa Height)
        let axY = primaryScreenHeight - (newFrame.origin.y + newFrame.height)
        let axOrigin = CGPoint(x: newFrame.origin.x, y: axY)
        let axSize = newFrame.size
        let targetRect = CGRect(origin: axOrigin, size: axSize)
        
        // 5. Apply Changes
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
                try? await Task.sleep(nanoseconds: 500_000_000) // Wait for animation
            }
            
            // 5b. Apply Frame Strategy
            // We try multiple strategies to handle different app behaviors (e.g. Firefox, stubborn windows).
            
            print("WindowTilingService: Target Frame (AX): \(targetRect)")
            
            var tilingSuccess = false
            let appName = NSRunningApplication(processIdentifier: thumbnail.processID)?.localizedName ?? ""
            
            // --- ATTEMPT 1: AppleScript Strategy ---
            // High success rate for tricky apps (Firefox, etc.) and standard apps alike.
            // Less "flickery" than fighting with AX updates.
            if !appName.isEmpty {
                print("WindowTilingService: Attempt 1 - AppleScript Strategy")
                
                // Activate app to ensure "front window" is correct for AppleScript
                if let app = NSRunningApplication(processIdentifier: thumbnail.processID) {
                    _ = await AXWindowUtils.activateApp(app)
                    AXUIElementPerformAction(window, kAXRaiseAction as CFString)
                    try? await Task.sleep(nanoseconds: 100_000_000) // Wait for activation
                }
                
                let scriptSource = """
                tell application "\(appName)"
                    if (count of windows) > 0 then
                        set bounds of front window to {\(Int(axOrigin.x)), \(Int(axOrigin.y)), \(Int(axOrigin.x + axSize.width)), \(Int(axOrigin.y + axSize.height))}
                    end if
                end tell
                """
                
                if let appleScript = NSAppleScript(source: scriptSource) {
                    var error: NSDictionary?
                    appleScript.executeAndReturnError(&error)
                    if let error = error {
                        print("WindowTilingService: AppleScript error: \(error)")
                    } else {
                        // Verify
                        try? await Task.sleep(nanoseconds: 100_000_000)
                        if let currentFrame = AXWindowUtils.getWindowFrame(from: window) {
                             let diff = AXWindowUtils.calculateFrameDifference(currentFrame, targetRect)
                             if diff < 50 { // AppleScript might be slightly loose
                                 print("WindowTilingService: AppleScript tiling successful (diff: \(diff))")
                                 tilingSuccess = true
                             }
                        }
                    }
                }
            }
            
            // --- ATTEMPT 2: Default Strategy (Direct Set) ---
            // Classic Position-then-Size approach.
            // Fast and works for most standard apps if AppleScript failed or wasn't applicable.
            if !tilingSuccess {
                print("WindowTilingService: Attempt 1 failed. Trying Default Strategy (Direct Set)...")
                
                for i in 0..<5 {
                    // Position BEFORE Size is generally safer for many apps (including Firefox)
                    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
                    try? await Task.sleep(nanoseconds: 20_000_000)
                    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    
                    // Re-assert just in case
                    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
                    
                    if let currentFrame = AXWindowUtils.getWindowFrame(from: window) {
                        let diff = AXWindowUtils.calculateFrameDifference(currentFrame, targetRect)
                        if diff < 20 {
                            print("WindowTilingService: Default Strategy Successful on iter \(i)")
                            tilingSuccess = true
                            break
                        }
                    }
                }
            }
            
            // --- ATTEMPT 3: Sophisticated Shrink-Move-Expand (AX) ---
            // Logic: Resize to smallest -> Move -> Resize to target.
            // Helpful for windows that are too large to move to the target position without hitting screen edges.
            if !tilingSuccess {
                print("WindowTilingService: Attempt 2 failed. Trying Shrink-Move-Expand Strategy...")
                
                // Step 1: Shrink
                print("WindowTilingService: Step 1 - Shrinking...")
                var smallSize = CGSize(width: 100, height: 100)
                if let smallSizeValue = AXValueCreate(.cgSize, &smallSize) {
                    for _ in 0..<5 {
                        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, smallSizeValue)
                        try? await Task.sleep(nanoseconds: 20_000_000)
                    }
                }
                
                // Step 2: Move
                print("WindowTilingService: Step 2 - Moving to \(axOrigin)...")
                for _ in 0..<10 {
                    AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue)
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                
                // Step 3: Expand
                print("WindowTilingService: Step 3 - Expanding to \(axSize)...")
                for _ in 0..<10 {
                    AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeValue)
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                
                // Verification
                AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, positionValue) // Final position re-assert
                try? await Task.sleep(nanoseconds: 50_000_000)
                
                if let currentFrame = AXWindowUtils.getWindowFrame(from: window) {
                    let diff = AXWindowUtils.calculateFrameDifference(currentFrame, targetRect)
                    print("WindowTilingService: Attempt 3 Result - Diff: \(diff)")
                    if diff < 20 { tilingSuccess = true }
                }
            }
            
            if !tilingSuccess {
                 print("WindowTilingService: All tiling attempts failed.")
            }
            
            // Ensure it's focused
            await WindowFocusService.focusWindow(windowID: windowID, thumbnail: thumbnail)
        }
    }
}
