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
    static func focusWindow(windowID: CGWindowID, thumbnail: WindowThumbnail) {
        print("WindowFocusService: Focusing window ID: \(windowID), processID: \(thumbnail.processID)")
        
        // 1. Activate the application first
        if let app = NSRunningApplication(processIdentifier: thumbnail.processID) {
            print("WindowFocusService: Activating app \(app.localizedName ?? "")")
            if #available(macOS 14.0, *) {
                NSApp.yieldActivation(to: app)
            } else {
                let success = app.activate(options: .activateIgnoringOtherApps)
                print("WindowFocusService: App activation result: \(success)")
            }
        }
        
        // Check Accessibility permissions
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options as CFDictionary)
        if !accessEnabled {
            print("WindowFocusService: WARNING - Accessibility permissions not granted!")
            print("WindowFocusService: Please enable in System Settings > Privacy & Security > Accessibility")
        }
        
        // Create AXUIElement for the app
        let appElement = AXUIElementCreateApplication(thumbnail.processID)
        
        // Fetch the window list through the app's AXUIElement
        var windowListRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowListRef)
        
        guard result == .success, let windows = windowListRef as? [AXUIElement] else {
            print("WindowFocusService: Failed to get windows list. Result: \(result.rawValue)")
            print("WindowFocusService: This might indicate missing Accessibility permissions.")
            print("WindowFocusService: Error details - AXError: \(result)")
            return
        }
        
        print("WindowFocusService: Found \(windows.count) AX windows, searching for window ID: \(windowID)")
        
        // Try to match by Index (Z-order correlation)
        // This is useful for overlapping windows where frames are identical
        let sortedWindowIDs = WindowDetectionService.getSortedWindowIDs(for: thumbnail.processID)
        print("WindowFocusService: Found \(sortedWindowIDs.count) valid CG windows")
        
        var targetWindow: AXUIElement?
        
        // Strategy 1: Index Matching (if counts match)
        if sortedWindowIDs.count == windows.count {
            if let index = sortedWindowIDs.firstIndex(of: windowID) {
                print("WindowFocusService: Found match by Z-order index: \(index)")
                if index < windows.count {
                    targetWindow = windows[index]
                }
            }
        }
        
        // Strategy 2: Frame Matching (Fallback or Verification)
        if targetWindow == nil {
            print("WindowFocusService: Falling back to frame matching")
            
            // Use thumbnail frame if available, or current frame
            let targetFrame = thumbnail.windowFrame
            print("WindowFocusService: Target window frame: \(targetFrame), title: \(thumbnail.windowTitle)")
            
            var bestMatch: (window: AXUIElement, score: Double)?
            var bestMatchFrame: CGRect?
            
            for (index, window) in windows.enumerated() {
                guard let windowFrame = getWindowFrame(from: window) else {
                    print("WindowFocusService: Window \(index) - could not get frame")
                    continue
                }
                
                // Get window title for debugging/matching
                var titleRef: CFTypeRef?
                var windowTitle = ""
                if AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
                   let title = titleRef as? String {
                    windowTitle = title
                }
                
                let score = calculateFrameDifference(windowFrame, targetFrame)
                print("WindowFocusService: Window \(index) - title: '\(windowTitle)', frame: \(windowFrame), score: \(score)")
                
                // Perfect match (within 10 pixels)
                if score < 10 {
                    // If we have multiple perfect matches, we might have a problem.
                    // But usually the first one (top-most) is the one we interact with if they are stacked.
                    // If they are NOT stacked, this finds the correct one.
                    if targetWindow == nil {
                         targetWindow = window
                         print("WindowFocusService: Found perfect match at index \(index)!")
                         // If checking for ambiguity, we could continue searching.
                         // But breaking early is usually safer unless we use index matching.
                         break 
                    }
                }
                
                // Secondary match: Title match + reasonable frame match
                if windowTitle == thumbnail.windowTitle && score < 50 {
                     if bestMatch == nil || score < bestMatch!.score {
                         bestMatch = (window, score)
                         bestMatchFrame = windowFrame
                     }
                }
                
                // Track best match based on frame score alone
                if bestMatch == nil || score < bestMatch!.score {
                    bestMatch = (window, score)
                    bestMatchFrame = windowFrame
                }
            }
            
            if targetWindow == nil {
                targetWindow = bestMatch?.window
                if let bestFrame = bestMatchFrame {
                    print("WindowFocusService: Using best match with score: \(bestMatch?.score ?? 0), frame: \(bestFrame)")
                }
            }
        }
        
        guard let window = targetWindow else {
            print("WindowFocusService: Could not find matching window for ID: \(windowID)")
            return
        }
        
        print("WindowFocusService: Found window, focusing...")
        
        // Increase delay to ensure app activation completes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            focusWindowElement(window)
        }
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
    
    private static func focusWindowElement(_ window: AXUIElement) {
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                performFocusActions(window)
            }
            return
        }
        
        performFocusActions(window)
    }
    
    private static func performFocusActions(_ window: AXUIElement) {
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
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
        
    }
}
