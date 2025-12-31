import SwiftUI
import Combine

@MainActor
class PreviewOverlayWindow: ObservableObject {
    private var overlayWindow: NSWindow?
    

    
    private var fadeAnimationTask: Task<Void, Never>?
    private var shouldKeepWindowOpen = false
    private var currentThumbnailID: CGWindowID?
    
    func update(with thumbnail: WindowThumbnail?, anchorWindow: NSWindow?) {
        fadeAnimationTask?.cancel()
        
        guard let thumbnail = thumbnail, let anchorWindow = anchorWindow else {
            // Delay hiding slightly to smooth out gaps
            fadeAnimationTask = Task {
                try? await Task.sleep(nanoseconds: 80_000_000) // 0.08s delay
                if !Task.isCancelled {
                    hide()
                }
            }
            return
        }
        
        shouldKeepWindowOpen = true
        let isNewWindow = currentThumbnailID != thumbnail.id
        currentThumbnailID = thumbnail.id
        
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
        
        // Center the window in available space (account for all padding and title bar)
        let horizontalPadding = (PreviewContent.glowPadding + PreviewContent.framePadding) * 2
        let verticalPadding = (PreviewContent.glowPadding * 2) + PreviewContent.framePadding + PreviewContent.titleBarHeight
        let totalWidth = targetWidth + horizontalPadding
        let totalHeight = targetHeight + verticalPadding
        let x = availableRect.midX - (totalWidth / 2)
        let y = availableRect.midY - (totalHeight / 2)
        let targetRect = NSRect(x: x, y: y, width: totalWidth, height: totalHeight)
        
        let targetSize = CGSize(width: targetWidth, height: targetHeight)
        updateContent(thumbnail: thumbnail, size: targetSize)
        
        guard let window = overlayWindow else { return }
        
        if window.isVisible {
            // Animate frame change smoothly
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().setFrame(targetRect, display: true)
                window.animator().alphaValue = 1.0
            }
        } else {
            // Initial appearance with scale animation
            let startRect = NSRect(
                x: targetRect.midX - totalWidth * 0.45,
                y: targetRect.midY - totalHeight * 0.45,
                width: totalWidth * 0.9,
                height: totalHeight * 0.9
            )
            
            window.setFrame(startRect, display: true)
            window.alphaValue = 0
            window.orderFront(nil)
            
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().setFrame(targetRect, display: true)
                window.animator().alphaValue = 1.0
            }
        }
    }
    
    func hide() {
        guard let window = overlayWindow, window.isVisible else { return }
        
        shouldKeepWindowOpen = false
        currentThumbnailID = nil
        
        // Animate out with scale
        let currentFrame = window.frame
        let targetFrame = NSRect(
            x: currentFrame.midX - currentFrame.width * 0.45,
            y: currentFrame.midY - currentFrame.height * 0.45,
            width: currentFrame.width * 0.9,
            height: currentFrame.height * 0.9
        )

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().setFrame(targetFrame, display: true)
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
        window.hasShadow = false // Disable window shadow, we use SwiftUI shadows
        window.ignoresMouseEvents = true // Pass through clicks

        self.overlayWindow = window
    }
    
    private func updateContent(thumbnail: WindowThumbnail, size: CGSize) {
        guard let window = overlayWindow else { return }
        
        let rootView = PreviewContent(
            thumbnail: thumbnail,
            size: size
        )
        
        if let hostingView = window.contentView as? NSHostingView<PreviewContent> {
            hostingView.rootView = rootView
        } else {
            let hostingView = NSHostingView(rootView: rootView)
            hostingView.wantsLayer = true
            hostingView.layer?.backgroundColor = .clear
            window.contentView = hostingView
        }
        
        let horizontalPadding = (PreviewContent.glowPadding + PreviewContent.framePadding) * 2
        let verticalPadding = (PreviewContent.glowPadding * 2) + PreviewContent.framePadding + PreviewContent.titleBarHeight
        window.setContentSize(NSSize(width: size.width + horizontalPadding, height: size.height + verticalPadding))
    }
}

private struct PreviewContent: View {
    let thumbnail: WindowThumbnail
    let size: CGSize

    static let framePadding: CGFloat = 8 // Glass frame padding
    static let glowPadding: CGFloat = 50 // Space for glow/shadow effects
    static let titleBarHeight: CGFloat = 38 // Title bar height

    @State private var hasAppeared = false

    private var appName: String? {
        NSRunningApplication(processIdentifier: thumbnail.processID)?.localizedName
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title bar
            HStack(spacing: 6) {
                if !thumbnail.windowTitle.isEmpty {
                    Text(thumbnail.windowTitle)
                        .fontWeight(.medium)
                }
                if let appName = appName {
                    Text("—")
                        .foregroundStyle(.white.opacity(0.5))
                    Text(appName)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
            }
            .font(.callout)
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.white.opacity(0.1))
                    .frame(height: 0.5)
            }

            // Preview content
            LiveWindowPreview(
                windowID: thumbnail.id,
                initialImage: thumbnail.image,
                isHovered: true, // Always animate in large preview
                windowFrame: thumbnail.windowFrame,
                windowTitle: thumbnail.windowTitle,
                appName: appName
            )
            .id(thumbnail.id) // Force recreation of StateObject when window ID changes
            .frame(width: size.width, height: size.height)
            .padding(Self.framePadding)
        }
        .background {
            RoundedRectangle(cornerRadius: 14)
                .fill(.ultraThinMaterial)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        }
        .padding(Self.glowPadding) // Extra space for glow/shadow
        .scaleEffect(hasAppeared ? 1.0 : 0.95)
        .opacity(hasAppeared ? 1.0 : 0)
        .onAppear {
            withAnimation(AnimationConfig.smoothSpring) {
                hasAppeared = true
            }
        }
    }
}
