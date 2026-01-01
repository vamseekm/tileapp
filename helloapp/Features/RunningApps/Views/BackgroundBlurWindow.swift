import SwiftUI
import AppKit
import Combine

@MainActor
class BackgroundBlurWindow: ObservableObject {
    private var window: NSWindow?
    // Published property to satisfy ObservableObject (even if unused for now)
    @Published var isVisible: Bool = false
    
    func show(animate: Bool = true) {
        if window == nil {
            setupWindow()
        }
        
        guard let window = window else { return }
        
        // Update frame to cover all screens
        window.setFrame(screenFrame, display: true)
        
        let targetAlpha: CGFloat = 0.4 // Reduced from 1.0 to make it less intense
        
        if animate {
            window.alphaValue = 0
            window.orderFront(nil)
            self.isVisible = true
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.3
                window.animator().alphaValue = targetAlpha
            }
        } else {
            window.alphaValue = targetAlpha
            window.orderFront(nil)
            self.isVisible = true
        }
    }
    
    func hide(animate: Bool = true) {
        guard let window = window else { return }
        
        if animate {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.3
                window.animator().alphaValue = 0
            }, completionHandler: {
                window.orderOut(nil)
                Task { @MainActor in
                    self.isVisible = false
                }
            })
        } else {
            window.orderOut(nil)
            self.isVisible = false
        }
    }
    
    private var screenFrame: NSRect {
        // Cover all screens
        var unionRect: NSRect = .zero
        for screen in NSScreen.screens {
            unionRect = unionRect.union(screen.frame)
        }
        return unionRect
    }
    
    private func setupWindow() {
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        
        window.isOpaque = false
        window.backgroundColor = .clear
        
        // Place it below the main app window but above desktop
        // Main app is usually .floating or .normal.
        // We want this to be behind the main app.
        // If main app is .floating, this should be .floating - 1
        window.level = NSWindow.Level(Int(NSWindow.Level.floating.rawValue) - 1)
        
        window.ignoresMouseEvents = true // Blur is purely visual, never block interaction with other apps
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        
        let visualEffect = NSVisualEffectView()
        visualEffect.material = .fullScreenUI
        visualEffect.blendingMode = .behindWindow
        visualEffect.state = .active
        
        // Use a custom layer to control opacity/intensity if needed, 
        // but just switching material to .fullScreenUI or .selection might be enough.
        // Let's add a subtle dark layer on top to dim it slightly without heavy blur
        // Or just rely on the material. .hudWindow is very thick. .fullScreenUI is standard macOS blur.
        // If we want "minimum", we can reduce the alpha of the window itself in show()
        
        window.contentView = visualEffect
        
        self.window = window
    }
}

