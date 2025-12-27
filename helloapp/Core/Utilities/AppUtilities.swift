//
//  AppUtilities.swift
//  helloapp
//
//  General-purpose application utilities such as terminating duplicate
//  instances of the app.
//

import Foundation
import AppKit

struct AppUtilities {
    
    /// Terminates other running instances of the application with the same bundle identifier.
    /// This ensures only one instance of the application is running at a time.
    static func terminateOtherInstances() {
        guard let bundleID = Bundle.main.bundleIdentifier else { return }
        
        let otherApps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        let currentApp = NSRunningApplication.current
        
        for otherApp in otherApps {
            if otherApp.processIdentifier != currentApp.processIdentifier {
                otherApp.terminate()
            }
        }
    }
}
