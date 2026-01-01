//
//  SideBarService.swift
//  helloapp
//
//  Created by Buddy on 19/11/25.
//
//  Manages sidebar visibility, position (left/right), and coordinates
//  with EdgeTriggerWindow instances to show/hide the sidebar on hover.
//

import AppKit
import Combine
import SwiftUI

class SideBarService: ObservableObject {
    @Published var isVisible: Bool = false
    @Published var isHoveringSideBar: Bool = false {
        didSet {
            updateVisibility()
        }
    }
    
    // The screen where the sidebar should currently appear
    weak var activeScreen: NSScreen?
    
    private var triggerWindows: [EdgeTriggerWindow] = []
    private var isIntroAnimationActive = false
    private var keyEventMonitor: Any?
    
    // Config
    enum SideBarPosition: String, CaseIterable, Identifiable {
        case left = "Left"
        case right = "Right"
        
        var id: String { rawValue }
    }
    
    @Published var position: SideBarPosition = .left {
        didSet {
            UserDefaults.standard.set(position.rawValue, forKey: "SideBarPosition")
            triggerWindows.forEach { $0.updateFrame() }
        }
    }
    
    func togglePosition() {
        position = position == .left ? .right : .left
    }
    
    init() {
        if let savedPosition = UserDefaults.standard.string(forKey: "SideBarPosition"),
           let loadedPosition = SideBarPosition(rawValue: savedPosition) {
            self.position = loadedPosition
        }
        
        // Listen for screen configuration changes to rebuild triggers
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // Monitor for ESC key to hide sidebar (global monitor works even when app isn't focused)
        keyEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return }

            // ESC key code is 53
            if event.keyCode == 53 && self.isVisible {
                DispatchQueue.main.async {
                    self.forceHideSideBar()
                }
            }
        }
    }

    deinit {
        if let monitor = keyEventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
    
    func playIntroAnimation() {
        isIntroAnimationActive = true
        activeScreen = NSScreen.main // For intro, default to main screen
        
        // Ensure triggers are hidden during intro
        triggerWindows.forEach { $0.orderOut(nil) }
        
        DispatchQueue.main.async {
            self.isVisible = true
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.isVisible = false
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.isIntroAnimationActive = false
                    self.setupTriggerWindows()
                }
            }
        }
    }
    
    func startMonitoring() {
        // Called on app launch if not playing intro
        if !isIntroAnimationActive {
            setupTriggerWindows()
        }
    }
    
    private var screenUpdateWorkItem: DispatchWorkItem?
    
    @objc private func screensDidChange() {
        // Rebuild triggers when displays change
        // Debounce the update to handle rapid-fire notifications and ensure screens are stable
        screenUpdateWorkItem?.cancel()
        
        // Immediate cleanup: Remove existing triggers to prevent interaction with dead screens
        triggerWindows.forEach { $0.close() }
        triggerWindows.removeAll()
        
        // Immediate State Reset: Prevent UI from accessing dead screen frames during transition
        // We set to nil (or main) immediately so any pending View updates default to a safe value
        self.activeScreen = NSScreen.main
        
        let workItem = DispatchWorkItem { [weak self] in
            self?.setupTriggerWindows()
            self?.activeScreen = NSScreen.main // Reset active screen to main on config change to be safe
        }
        
        screenUpdateWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: workItem)
    }
    
    private func setupTriggerWindows() {
        // Clear existing triggers
        triggerWindows.forEach { $0.close() }
        triggerWindows.removeAll()
        
        // Create a trigger for each screen
        for screen in NSScreen.screens {
            let trigger = EdgeTriggerWindow(sideBarService: self, screen: screen)
            trigger.updateFrame()
            trigger.orderFront(nil)
            triggerWindows.append(trigger)
        }
    }
    
    func showSideBar(on screen: NSScreen? = nil) {
        guard !isIntroAnimationActive else { return }

        // If a screen is specified, update activeScreen.
        // If nil (e.g. keyboard shortcut?), fallback to main.
        if let screen = screen {
            self.activeScreen = screen
        } else if self.activeScreen == nil {
             self.activeScreen = NSScreen.main
        }

        isVisible = true
        triggerWindows.forEach { $0.hide() } // Smoothly hide triggers

        // Schedule a safety hide in case user triggers sidebar but never hovers content
        // This prevents the sidebar from getting stuck visible
        scheduleSafetyHide()
    }

    private func scheduleSafetyHide() {
        safetyHideWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            // Only hide if not being hovered
            if !self.isHoveringSideBar && self.isVisible {
                self.isVisible = false
                self.triggerWindows.forEach { $0.show() }
            }
        }

        safetyHideWorkItem = workItem
        // 3 second safety timeout - long enough for user to reach sidebar
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: workItem)
    }

    private func cancelSafetyHide() {
        safetyHideWorkItem?.cancel()
        safetyHideWorkItem = nil
    }
    
    func hideSideBar() {
        guard !isIntroAnimationActive else { return }
        // Only hide if we are not hovering the sidebar content
        if !isHoveringSideBar {
            isVisible = false
        }
    }

    func forceHideSideBar() {
        guard !isIntroAnimationActive else { return }
        isHoveringSideBar = false
        isVisible = false
        triggerWindows.forEach { $0.show() }
    }
    
    private var hideWorkItem: DispatchWorkItem?
    private var safetyHideWorkItem: DispatchWorkItem?
    
    private func updateVisibility() {
        // Cancel any pending hide operation
        hideWorkItem?.cancel()

        if isHoveringSideBar {
            // User is hovering sidebar - cancel any safety hide and keep visible
            cancelSafetyHide()
            isVisible = true
            triggerWindows.forEach { $0.hide() }
        } else {
            // Schedule a delayed hide
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if !self.isHoveringSideBar {
                    self.isVisible = false
                    self.triggerWindows.forEach { $0.show() }
                }
            }

            hideWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
        }
    }
}
