import AppKit
import ScreenCaptureKit
import CoreGraphics
import ApplicationServices
import Combine

class PermissionsService: ObservableObject {
    @Published var hasScreenRecordingPermission = false
    @Published var hasAccessibilityPermission = false
    
    static let shared = PermissionsService()
    
    init() {
        checkPermissions()
    }
    
    func checkPermissions() {
        checkScreenRecordingPermission()
        checkAccessibilityPermission()
    }
    
    private func checkScreenRecordingPermission() {
        if #available(macOS 11.0, *) {
            self.hasScreenRecordingPermission = CGPreflightScreenCaptureAccess()
        } else {
            // Fallback for older macOS, though SCKit requires 12.3+ so this app likely targets newer OS
            self.hasScreenRecordingPermission = false
        }
    }
    
    private func checkAccessibilityPermission() {
        self.hasAccessibilityPermission = AXIsProcessTrusted()
    }
    
    func requestScreenRecordingPermission() {
        // There is no direct API to request screen recording permission.
        // We can trigger it by trying to capture, or just guide the user to System Settings.
        // CGRequestScreenCaptureAccess() triggers the dialog if not already denied.
        if #available(macOS 11.0, *) {
            CGRequestScreenCaptureAccess()
        }
        
        // Open System Settings if needed
        if !hasScreenRecordingPermission {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(url)
            }
        }
    }
    
    func requestAccessibilityPermission() {
        let options: NSDictionary = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String : true]
        let accessEnabled = AXIsProcessTrustedWithOptions(options)
        
        if !accessEnabled {
             if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        }
        
        // Also prompt for Automation permissions if needed (AppleScript usage)
        // There isn't a direct API to trigger the "Automation" prompt other than running a script.
        // The first time we run AppleScript (in WindowTilingService), macOS should prompt the user.
    }
    
    var allPermissionsGranted: Bool {
        return hasScreenRecordingPermission && hasAccessibilityPermission
    }
}

