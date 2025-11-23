//
//  WindowDetectionService.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import CoreGraphics

struct WindowDetectionService {
    /// Checks if a process has visible windows
    static func hasWindows(processID: pid_t) -> Bool {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        
        for windowInfo in windowList {
            if let ownerPID = windowInfo[kCGWindowOwnerPID as String] as? pid_t,
               ownerPID == processID {
                if isValidWindow(windowInfo) {
                    return true
                }
            }
        }
        return false
    }
    
    /// Gets sorted list of valid window IDs for a process (Z-order: front to back)
    static func getSortedWindowIDs(for processID: pid_t) -> [CGWindowID] {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }
        
        var windowIDs: [CGWindowID] = []
        
        for windowInfo in windowList {
            if let ownerPID = windowInfo[kCGWindowOwnerPID as String] as? pid_t,
               ownerPID == processID {
                if isValidWindow(windowInfo),
                   let windowID = windowInfo[kCGWindowNumber as String] as? CGWindowID {
                    windowIDs.append(windowID)
                }
            }
        }
        
        return windowIDs
    }
    
    /// Gets a map of Process ID to list of sorted valid window IDs, and a list of PIDs in Z-order
    static func getAllWindowIDsByProcessID() -> (map: [pid_t: [CGWindowID]], zOrderedPIDs: [pid_t]) {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return ([:], [])
        }
        
        var processWindows: [pid_t: [CGWindowID]] = [:]
        var zOrderedPIDs: [pid_t] = []
        var seenPIDs: Set<pid_t> = []
        
        for windowInfo in windowList {
            if let ownerPID = windowInfo[kCGWindowOwnerPID as String] as? pid_t,
               isValidWindow(windowInfo),
               let windowID = windowInfo[kCGWindowNumber as String] as? CGWindowID {
                processWindows[ownerPID, default: []].append(windowID)
                
                if !seenPIDs.contains(ownerPID) {
                    zOrderedPIDs.append(ownerPID)
                    seenPIDs.insert(ownerPID)
                }
            }
        }
        
        return (processWindows, zOrderedPIDs)
    }
    
    private static func isValidWindow(_ windowInfo: [String: Any]) -> Bool {
        if let bounds = windowInfo[kCGWindowBounds as String] as? [String: Any],
           let width = bounds["Width"] as? CGFloat,
           let height = bounds["Height"] as? CGFloat,
           width >= 50, height >= 50 {
            if let layer = windowInfo[kCGWindowLayer as String] as? Int, layer == 0 {
                return true
            }
        }
        return false
    }
    
    /// Gets window information by window ID
    static func getWindowInfo(windowID: CGWindowID) -> [String: Any]? {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        
        for windowInfo in windowList {
            if let windowIDValue = windowInfo[kCGWindowNumber as String] as? CGWindowID,
               windowIDValue == windowID {
                return windowInfo
            }
        }
        return nil
    }
    
    /// Gets a map of Window ID to window info dictionary
    static func getWindowInfoMap() -> [CGWindowID: [String: Any]] {
        guard let windowList = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] else {
            return [:]
        }
        
        var map: [CGWindowID: [String: Any]] = [:]
        for windowInfo in windowList {
            if let windowID = windowInfo[kCGWindowNumber as String] as? CGWindowID {
                map[windowID] = windowInfo
            }
        }
        return map
    }
    
    /// Extracts frame from window info dictionary
    static func extractFrame(from windowInfo: [String: Any]) -> CGRect? {
        guard let bounds = windowInfo[kCGWindowBounds as String] as? [String: Any],
              let x = bounds["X"] as? CGFloat,
              let y = bounds["Y"] as? CGFloat,
              let width = bounds["Width"] as? CGFloat,
              let height = bounds["Height"] as? CGFloat else {
            return nil
        }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
