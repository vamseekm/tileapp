//
//  AXWindowUtils.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import ApplicationServices

struct AXWindowUtils {
    
    /// Activates an application and waits for it to be active
    static func activateApp(_ app: NSRunningApplication) async -> Bool {
        print("AXWindowUtils: Activating app \(app.localizedName ?? "")")
        
        // Try multiple activation methods
        if #available(macOS 14.0, *) {
            NSApp.yieldActivation(to: app)
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
        
        // Wait for it to be active
        for _ in 0..<50 { // Wait up to 0.5 second total
            if app.isActive { return true }
            try? await Task.sleep(nanoseconds: 10_000_000) // 0.01s
        }
        
        // Force activate again if needed (aggressive fallback)
        print("AXWindowUtils: Force activating app (fallback)")
        if #available(macOS 14.0, *) {
            NSApp.yieldActivation(to: app)
        } else {
            app.activate(options: [.activateIgnoringOtherApps])
        }
        
        for _ in 0..<20 {
            if app.isActive { return true }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        
        return app.isActive
    }
    
    /// Finds a window with retries
    static func findWindowWithRetries(windowID: CGWindowID, processID: pid_t, thumbnail: WindowThumbnail) async -> AXUIElement? {
        for _ in 1...10 {
            if let window = findWindow(windowID: windowID, processID: processID, thumbnail: thumbnail) {
                return window
            }
            // print("AXWindowUtils: Window not found, retrying (attempt \(attempt))...")
            try? await Task.sleep(nanoseconds: 10_000_000) // 0.01s
        }
        return nil
    }
    
    /// Finds a specific window using multiple strategies
    static func findWindow(windowID: CGWindowID, processID: pid_t, thumbnail: WindowThumbnail) -> AXUIElement? {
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
    
    /// Gets the frame of an AXUIElement window
    static func getWindowFrame(from window: AXUIElement) -> CGRect? {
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
    
    /// Calculates difference between two frames
    static func calculateFrameDifference(_ frame1: CGRect, _ frame2: CGRect) -> Double {
        let posDiff = abs(frame1.origin.x - frame2.origin.x) + abs(frame1.origin.y - frame2.origin.y)
        let sizeDiff = abs(frame1.width - frame2.width) + abs(frame1.height - frame2.height)
        return Double(posDiff + sizeDiff)
    }
}
