//
//  SideBarService.swift
//  helloapp
//
//  Created by Buddy on 19/11/25.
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
    
    private var triggerWindow: EdgeTriggerWindow?
    private var isIntroAnimationActive = false
    
    // Config
    enum SideBarPosition: String, CaseIterable, Identifiable {
        case left = "Left"
        case right = "Right"
        
        var id: String { rawValue }
    }
    
    @Published var position: SideBarPosition = .left {
        didSet {
            UserDefaults.standard.set(position.rawValue, forKey: "SideBarPosition")
            triggerWindow?.updateFrame()
        }
    }
    
    init() {
        if let savedPosition = UserDefaults.standard.string(forKey: "SideBarPosition"),
           let loadedPosition = SideBarPosition(rawValue: savedPosition) {
            self.position = loadedPosition
        }
    }
    
    func playIntroAnimation() {
        isIntroAnimationActive = true
        
        // Ensure trigger is hidden during intro
        triggerWindow?.orderOut(nil)
        
        DispatchQueue.main.async {
            self.isVisible = true
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                self.isVisible = false
                
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    self.isIntroAnimationActive = false
                    self.setupTriggerWindow()
                }
            }
        }
    }
    
    func startMonitoring() {
        // Called on app launch if not playing intro
        if !isIntroAnimationActive {
            setupTriggerWindow()
        }
    }
    
    private func setupTriggerWindow() {
        if triggerWindow == nil {
            triggerWindow = EdgeTriggerWindow(sideBarService: self)
        }
        triggerWindow?.updateFrame()
        triggerWindow?.orderFront(nil)
    }
    
    func showSideBar() {
        guard !isIntroAnimationActive else { return }
        isVisible = true
        triggerWindow?.hide() // Smoothly hide trigger
    }
    
    func hideSideBar() {
        guard !isIntroAnimationActive else { return }
        // Only hide if we are not hovering the sidebar content
        if !isHoveringSideBar {
            isVisible = false
        }
    }
    
    private var hideWorkItem: DispatchWorkItem?
    
    private func updateVisibility() {
        // Cancel any pending hide operation
        hideWorkItem?.cancel()
        
        if isHoveringSideBar {
            isVisible = true
            triggerWindow?.hide() // Hide trigger when sidebar is interacted with
        } else {
            // Schedule a delayed hide
            let workItem = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if !self.isHoveringSideBar {
                    self.isVisible = false
                    self.triggerWindow?.show() // Show trigger when sidebar hides
                }
            }
            
            hideWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
        }
    }
}
