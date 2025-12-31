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
        
        let activated = await AXWindowUtils.activateApp(app)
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
        guard let window = await AXWindowUtils.findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
            print("WindowFocusService: Could not find matching window after retries")
            return
        }
        
        // 4. Focus the specific window
        await focusWindowElement(window)
    }
    

    

    
    /// Focuses a window when we already have the AXUIElement
    static func focusWindow(_ window: AXUIElement, processID: pid_t) async {
        print("WindowFocusService: Focusing known window element for process \(processID)")
        
        // 1. Activate the application first
        if let app = NSRunningApplication(processIdentifier: processID) {
             _ = await AXWindowUtils.activateApp(app)
        }
        
        // 2. Focus the specific window
        await focusWindowElement(window)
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
        // 1. Raise the window first (physical layer)
        let raiseResult = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        print("WindowFocusService: AXRaiseAction result: \(raiseResult.rawValue)")
        
        // 2. Set as Main Window (logical layer)
        let mainValue: CFTypeRef = kCFBooleanTrue!
        let mainResult = AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, mainValue)
        print("WindowFocusService: kAXMainAttribute set result: \(mainResult.rawValue)")
        
        // 3. Optional: Set Frontmost (private attribute)
        // "AXFrontmost"
        AXUIElementSetAttributeValue(window, "AXFrontmost" as CFString, kCFBooleanTrue!)
        
        // Small delay to let the window manager catch up
        try? await Task.sleep(nanoseconds: 20_000_000) // 0.02s
        
        // 4. Set Focus (accessibility layer) - Retry loop
        for i in 1...5 {
            let focusValue: CFTypeRef = kCFBooleanTrue!
            let focusResult = AXUIElementSetAttributeValue(window, kAXFocusedAttribute as CFString, focusValue)
            print("WindowFocusService: kAXFocusedAttribute set result (attempt \(i)): \(focusResult.rawValue)")
            
            if focusResult == .success {
                return
            }
            
            // If failed, try raising again
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
            try? await Task.sleep(nanoseconds: 50_000_000) // 0.05s
        }
        print("WindowFocusService: Warning - kAXFocusedAttribute failed after retries.")
    }

    static func closeWindow(windowID: CGWindowID, thumbnail: WindowThumbnail) async {
        print("WindowFocusService: Closing window ID: \(windowID)")
        
        // 1. Find the window
        guard let window = await AXWindowUtils.findWindowWithRetries(windowID: windowID, processID: thumbnail.processID, thumbnail: thumbnail) else {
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
