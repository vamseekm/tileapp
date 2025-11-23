import SwiftUI
import Combine

@MainActor
class PreviewOverlayWindow: ObservableObject {
    private var overlayWindow: NSWindow?
    
    // We need a SideBarService instance to satisfy the EnvironmentObject requirement of LiveWindowPreview.
    private let sideBarServiceStub: SideBarService = {
        let service = SideBarService()
        service.isVisible = true
        return service
    }()
    
    private var fadeAnimationTask: Task<Void, Never>?
    private var shouldKeepWindowOpen = false
    
    func update(with thumbnail: WindowThumbnail?, anchorWindow: NSWindow?) {
        fadeAnimationTask?.cancel()
        
        guard let thumbnail = thumbnail, let anchorWindow = anchorWindow else {
            // Delay hiding slightly to smooth out gaps
            fadeAnimationTask = Task {
                try? await Task.sleep(nanoseconds: 50_000_000) // 0.05s delay
                if !Task.isCancelled {
                    hide()
                }
            }
            return
        }
        
        shouldKeepWindowOpen = true
        
        if overlayWindow == nil {
            setupWindow()
        }
        
        guard let screen = anchorWindow.screen ?? NSScreen.main else { return }
        
        // Calculate Layout
        let screenFrame = screen.visibleFrame
        
        // Calculate available space
        let isLeftSidebar = anchorWindow.frame.midX < screenFrame.midX
        let availableHeight = screenFrame.height
        
        let availableRect: NSRect
        let availableWidth: CGFloat
        
        if isLeftSidebar {
            let startX = anchorWindow.frame.maxX
            availableWidth = screenFrame.maxX - startX
            availableRect = NSRect(x: startX, y: screenFrame.minY, width: availableWidth, height: availableHeight)
        } else {
            let endX = anchorWindow.frame.minX
            availableWidth = endX - screenFrame.minX
            availableRect = NSRect(x: screenFrame.minX, y: screenFrame.minY, width: availableWidth, height: availableHeight)
        }
        
        // Target Area logic: Try to occupy ~60% of the available area
        let aspectRatio = thumbnail.windowFrame.width / thumbnail.windowFrame.height
        let availableArea = availableWidth * availableHeight
        let targetArea = availableArea * 0.6
        
        let h = sqrt(targetArea / aspectRatio)
        let w = h * aspectRatio
        
        // Clamp to max dimensions
        let maxWidth = availableWidth * 0.9
        let maxHeight = availableHeight * 0.9
        
        let scale = min(1.0, min(maxWidth / w, maxHeight / h))
        let targetWidth = w * scale
        let targetHeight = h * scale
        
        // Center the window in available space
        let x = availableRect.midX - (targetWidth / 2)
        let y = availableRect.midY - (targetHeight / 2)
        let targetRect = NSRect(x: x, y: y, width: targetWidth, height: targetHeight)
        
        let targetSize = CGSize(width: targetWidth, height: targetHeight)
        updateContent(thumbnail: thumbnail, size: targetSize)
        
        guard let window = overlayWindow else { return }
        
        // Update frame immediately to avoid flutter
        window.setFrame(targetRect, display: true)
        
        if window.isVisible {
            window.animator().alphaValue = 1.0
        } else {
            window.alphaValue = 0
            window.orderFront(nil)
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                window.animator().alphaValue = 1.0
            }
        }
    }
    
    func hide() {
        guard let window = overlayWindow, window.isVisible else { return }
        
        shouldKeepWindowOpen = false
        
        // Immediately stop rendering content to ensure stream is cut
        // We replace the content view with an empty view to force SwiftUI to tear down LiveWindowPreview
        // and trigger its onDisappear
        if window.contentView is NSHostingView<PreviewContent> {
             // This is a bit of a hack: by clearing the root view or setting it to something else, 
             // we ensure the old LiveWindowPreview is destroyed. 
             // However, NSHostingView.rootView is not optional.
             // Ideally, we rely on 'window.orderOut' which happens after animation.
             // To force it earlier, we can check 'shouldKeepWindowOpen' inside PreviewContent?
             // Or we can just trust onDisappear.
        }

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            window.animator().alphaValue = 0
        }, completionHandler: {
            Task { @MainActor in
                if !self.shouldKeepWindowOpen {
                    window.orderOut(nil)
                    // Crucial: Set content to nil or empty to force deallocation of the view hierarchy
                    // This ensures LiveWindowPreview.onDisappear is called if it wasn't already
                    window.contentView = nil 
                }
            }
        })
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
        window.level = .floating
        window.hasShadow = true
        window.ignoresMouseEvents = true // Pass through clicks
        
        self.overlayWindow = window
    }
    
    private func updateContent(thumbnail: WindowThumbnail, size: CGSize) {
        guard let window = overlayWindow else { return }
        
        let rootView = PreviewContent(
            thumbnail: thumbnail,
            size: size,
            sideBarService: sideBarServiceStub
        )
        
        if let hostingView = window.contentView as? NSHostingView<PreviewContent> {
            hostingView.rootView = rootView
        } else {
            let hostingView = NSHostingView(rootView: rootView)
            window.contentView = hostingView
        }
        
        window.setContentSize(NSSize(width: size.width, height: size.height))
    }
}

private struct PreviewContent: View {
    let thumbnail: WindowThumbnail
    let size: CGSize
    let sideBarService: SideBarService
    
    var body: some View {
        LiveWindowPreview(
            windowID: thumbnail.id,
            initialImage: thumbnail.image,
            isHovered: true, // Always animate in large preview
            windowFrame: thumbnail.windowFrame,
            windowTitle: thumbnail.windowTitle
        )
        .id(thumbnail.id) // Force recreation of StateObject when window ID changes
        .environmentObject(sideBarService)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary, lineWidth: 1)
        )
        .shadow(radius: 20)
        .frame(width: size.width, height: size.height)
    }
}
