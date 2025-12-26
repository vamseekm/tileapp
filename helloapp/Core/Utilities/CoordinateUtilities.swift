import Foundation
import AppKit

struct CoordinateUtilities {
    
    /// Converts a Quartz rectangle (origin top-left) to Cocoa coordinates (origin bottom-left)
    /// relative to a specific screen height (usually primary screen).
    /// - Parameters:
    ///   - quartzRect: The rectangle in Quartz coordinates.
    ///   - primaryScreenHeight: The height of the primary screen (NSScreen.screens.first).
    /// - Returns: The rectangle in Cocoa coordinates.
    static func convertQuartzToCocoa(rect quartzRect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        return CGRect(
            x: quartzRect.origin.x,
            y: primaryScreenHeight - (quartzRect.origin.y + quartzRect.height),
            width: quartzRect.width,
            height: quartzRect.height
        )
    }
    
    /// Converts a Cocoa rectangle (origin bottom-left) to Quartz coordinates (origin top-left)
    /// relative to a specific screen height.
    /// - Parameters:
    ///   - cocoaRect: The rectangle in Cocoa coordinates.
    ///   - primaryScreenHeight: The height of the primary screen.
    /// - Returns: The rectangle in Quartz coordinates.
    static func convertCocoaToQuartz(rect cocoaRect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        // The math is identical because it's just flipping Y relative to height
        return CGRect(
            x: cocoaRect.origin.x,
            y: primaryScreenHeight - (cocoaRect.origin.y + cocoaRect.height),
            width: cocoaRect.width,
            height: cocoaRect.height
        )
    }
    
    /// Gets the primary screen height safely.
    static var primaryScreenHeight: CGFloat {
        return NSScreen.screens.first?.frame.height ?? 1080
    }
    
    /// Checks if a window center (in Quartz coordinates) is contained within a screen (in Cocoa coordinates).
    static func isWindow(_ windowFrame: CGRect, on screen: NSScreen) -> Bool {
        let windowCenter = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        let primaryHeight = primaryScreenHeight
        
        let screenQuartzFrame = convertCocoaToQuartz(rect: screen.frame, primaryScreenHeight: primaryHeight)
        
        return screenQuartzFrame.contains(windowCenter)
    }
}
