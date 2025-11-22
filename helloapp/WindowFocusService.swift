//
//  WindowFocusService.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import CoreGraphics
import ApplicationServices

struct WindowFocusService {
    /// Focuses a window by its window ID using AXUIElement directly
    static func focusWindow(windowID: CGWindowID, thumbnail: WindowThumbnail) async {
        print("WindowFocusService: Focusing window ID: \(windowID), processID: \(thumbnail.processID)")
        
        // 1. Activate the application first and wait for it
        guard let app = NSRunningApplication(processIdentifier: thumbnail.processID) else {
            print("WindowFocusService: Could not find running application")
            return
        }
        
        let activated = await activateApp(app)
        if !activated {
            print("WindowFocusService: Failed to activate app, proceeding anyway...")
        }
        
        // 2. Check Accessibility permissions
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if !accessEnabled {
            print("WindowFocusService: WARNING - Accessibility permissions not granted!")
            return
        }
        
        // 3. Find the window (with retries)
        guard let window = await findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
            print("WindowFocusService: Could not find matching window after retries")
            return
        }
        
        // 4. Focus the specific window
        await focusWindowElement(window)
    }
    

    
    private static func activateApp(_ app: NSRunningApplication) async -> Bool {
        print("WindowFocusService: Activating app \(app.localizedName ?? "")")
        
        // Try multiple activation methods
        if #available(macOS 14.0, *) {
            NSApp.yieldActivation(to: app)
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
        
        // Wait for it to be active
        for _ in 0..<20 { // Wait up to 0.2 second total
            if app.isActive { return true }
            try? await Task.sleep(nanoseconds: 10_000_000) // 0.01s
        }
        
        // Force activate again if needed
        app.activate(options: [.activateIgnoringOtherApps])
        return app.isActive
    }
    
    private static func findWindowWithRetries(windowID: CGWindowID, processID: pid_t, thumbnail: WindowThumbnail) async -> AXUIElement? {
        for attempt in 1...10 {
            if let window = findWindow(windowID: windowID, processID: processID, thumbnail: thumbnail) {
                return window
            }
            // print("WindowFocusService: Window not found, retrying (attempt \(attempt))...")
            try? await Task.sleep(nanoseconds: 10_000_000) // 0.01s
        }
        return nil
    }
    
    private static func findWindow(windowID: CGWindowID, processID: pid_t, thumbnail: WindowThumbnail) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(processID)
        
        var windowListRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowListRef)
        
        guard result == .success, let windows = windowListRef as? [AXUIElement] else {
            return nil
        }
        
        // Strategy 1: AXWindowNumber / _AXWindowNumber
        for window in windows {
            var value: CFTypeRef?
            // Try standard attribute
            if AXUIElementCopyAttributeValue(window, "AXWindowNumber" as CFString, &value) == .success,
               let number = value as? NSNumber, CGWindowID(number.uint32Value) == windowID {
                return window
            }
            // Try private attribute
            if AXUIElementCopyAttributeValue(window, "_AXWindowNumber" as CFString, &value) == .success,
               let number = value as? NSNumber, CGWindowID(number.uint32Value) == windowID {
                return window
            }
        }
        
        // Strategy 2: Frame Matching (Fallback)
            let targetFrame = thumbnail.windowFrame
        var bestMatch: (window: AXUIElement, score: Double)?
            
        for window in windows {
            guard let windowFrame = getWindowFrame(from: window) else { continue }
                
            // Get title
                var titleRef: CFTypeRef?
                var windowTitle = ""
                if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
                   let title = titleRef as? String {
                    windowTitle = title
                }
                
                let score = calculateFrameDifference(windowFrame, targetFrame)
                
            // Perfect match
                if score < 10 {
                if windowTitle == thumbnail.windowTitle { return window } // Strong match
                if bestMatch == nil { bestMatch = (window, score) } // Keep first perfect match
                }
                
            // Secondary match
                if windowTitle == thumbnail.windowTitle && score < 50 {
                if bestMatch == nil || score < bestMatch!.score {
                    bestMatch = (window, score)
                }
                }
            }
            
        return bestMatch?.window
    }
    
    private static func getWindowFrame(from window: AXUIElement) -> CGRect? {
        var positionRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        
        let posResult = AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &positionRef)
        let sizeResult = AXUIElementCopyAttributeValue(window, kAXSizeAttribute as CFString, &sizeRef)
        
        guard posResult == .success, sizeResult == .success,
              let posValue = positionRef,
              let sizeValue = sizeRef else {
            return nil
        }
        
        var axPos = CGPoint.zero
        var axSize = CGSize.zero
        
        guard AXValueGetValue(posValue as! AXValue, .cgPoint, &axPos),
              AXValueGetValue(sizeValue as! AXValue, .cgSize, &axSize) else {
            return nil
        }
        
        return CGRect(origin: axPos, size: axSize)
    }
    
    private static func calculateFrameDifference(_ frame1: CGRect, _ frame2: CGRect) -> Double {
        let posDiff = abs(frame1.origin.x - frame2.origin.x) + abs(frame1.origin.y - frame2.origin.y)
        let sizeDiff = abs(frame1.width - frame2.width) + abs(frame1.height - frame2.height)
        return Double(posDiff + sizeDiff)
    }
    
    private static func focusWindowElement(_ window: AXUIElement) async {
        print("WindowFocusService: Focusing window element directly")
        
        // Check if window is minimized and unminimize it first
        var minimizedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, kAXMinimizedAttribute as CFString, &minimizedRef) == .success,
           let minimized = minimizedRef as? Bool, minimized {
            print("WindowFocusService: Window is minimized, unminimizing...")
            let unminimizeValue: CFTypeRef = kCFBooleanFalse!
            let unminResult = AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, unminimizeValue)
            print("WindowFocusService: Unminimize result: \(unminResult.rawValue)")
            
            // Wait a bit after unminimizing
            try? await Task.sleep(nanoseconds: 50_000_000) // 0.05s
            await performFocusActions(window)
            return
        }
        
        await performFocusActions(window)
    }
    
    private static func performFocusActions(_ window: AXUIElement) async {
        // First, try to set as main window (this often helps)
        let mainValue: CFTypeRef = kCFBooleanTrue!
        let mainResult = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, mainValue)
        print("WindowFocusService: kAXMainAttribute set result: \(mainResult.rawValue)")
        
        // Raise the window using AXRaiseAction
        let raiseResult = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        print("WindowFocusService: AXRaiseAction result: \(raiseResult.rawValue)")
        
        if raiseResult != .success {
            print("WindowFocusService: Warning - AXRaiseAction failed. Error code: \(raiseResult.rawValue)")
        }
        
        // Small delay before setting focus
        try? await Task.sleep(nanoseconds: 10_000_000) // 0.01s
        
            // Set focus directly using kAXFocusedAttribute
            let focusValue: CFTypeRef = kCFBooleanTrue!
            let focusResult = AXUIElementSetAttributeValue(window, kAXFocusedAttribute as CFString, focusValue)
            print("WindowFocusService: kAXFocusedAttribute set result: \(focusResult.rawValue)")
            
            if focusResult != .success {
                print("WindowFocusService: Warning - kAXFocusedAttribute failed. Error code: \(focusResult.rawValue)")
                print("WindowFocusService: This might indicate:")
                print("  - Window is in a different space")
                print("  - Missing Accessibility permissions")
                print("  - Window doesn't accept focus")
            }
    }

    static func closeWindow(windowID: CGWindowID, thumbnail: WindowThumbnail) async {
        print("WindowFocusService: Closing window ID: \(windowID)")
        
        // 1. Find the window
        guard let window = await findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
            print("WindowFocusService: Could not find window to close")
            return
        }
        
        // 2. Get Close Button
        var closeButtonRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(window, kAXCloseButtonAttribute as CFString, &closeButtonRef)
        
        guard result == .success, let closeButton = closeButtonRef else {
            print("WindowFocusService: Could not find close button (Error: \(result.rawValue))")
            return
        }
        
        // 3. Press Close Button
        let pressResult = AXUIElementPerformAction(closeButton as! AXUIElement, kAXPressAction as CFString)
        print("WindowFocusService: Close button press result: \(pressResult.rawValue)")
    }
}
