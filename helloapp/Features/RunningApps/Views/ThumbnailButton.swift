import SwiftUI

struct ThumbnailButton: View {
    let thumbnail: WindowThumbnail
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    @State private var isPressed = false
    @State private var isHovered = false
    @State private var isCloseHovered = false
    @State private var closeButtonScale: CGFloat = 0
    
    private var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 1080
    }
    
    // Check if the window is currently on the active sidebar screen
    private var isOnActiveScreen: Bool {
        guard let activeScreen = sideBarService.activeScreen else { return true } // Default to true if unsure
        
        let windowCenter = CGPoint(x: thumbnail.windowFrame.midX, y: thumbnail.windowFrame.midY)
        
        // Convert active screen frame to global coordinates (Quartz) if needed, 
        // but NSScreen.frame is usually in Cocoa coordinates (origin bottom-left).
        // WindowFrame is usually top-left origin (Quartz).
        // Let's standardise on checking if the screen contains the center.
        
        // We compare against all screens to find "which screen is this window on", then compare that screen to activeScreen.
        // Or simpler: check if active screen contains the window center.
        
        // Need to be careful with coordinate systems.
        // thumbnail.windowFrame is typically from CGWindowInfo (Quartz: Origin Top-Left).
        // NSScreen.frame is Cocoa (Origin Bottom-Left).
        
        let cocoaFrame = activeScreen.frame
        let quartzY = primaryScreenHeight - (cocoaFrame.origin.y + cocoaFrame.height)
        let activeScreenQuartzFrame = CGRect(
             x: cocoaFrame.origin.x,
             y: quartzY,
             width: cocoaFrame.width,
             height: cocoaFrame.height
        )
        
        return activeScreenQuartzFrame.contains(windowCenter)
    }
    
    private var targetScreenInfo: (frame: CGRect, visibleFrame: CGRect) {
        let windowCenter = CGPoint(x: thumbnail.windowFrame.midX, y: thumbnail.windowFrame.midY)
        
        // Try to find which screen the window is on
        let screen = NSScreen.screens.first { screen in
            let cocoaFrame = screen.frame
            let quartzY = primaryScreenHeight - (cocoaFrame.origin.y + cocoaFrame.height)
            let quartzFrame = CGRect(
                x: cocoaFrame.origin.x,
                y: quartzY,
                width: cocoaFrame.width,
                height: cocoaFrame.height
            )
            return quartzFrame.contains(windowCenter)
        } ?? NSScreen.main ?? NSScreen.screens[0]
        
        return (screen.frame, screen.visibleFrame)
    }
    
    var body: some View {
        let (screenFrameCocoa, _) = targetScreenInfo
        let isActive = isOnActiveScreen
        
        // We need Quartz coordinates for the screen frame to properly calculate relative position
        // of the window frame (which is in Quartz coordinates).
        let quartzY = primaryScreenHeight - (screenFrameCocoa.origin.y + screenFrameCocoa.height)
        let screenFrameQuartz = CGRect(
            x: screenFrameCocoa.origin.x,
            y: quartzY,
            width: screenFrameCocoa.width,
            height: screenFrameCocoa.height
        )
        
        return ZStack {
            // Container representing the screen
            ZStack(alignment: .topLeading) {
                // Screen Background
                RoundedRectangle(cornerRadius: 8)
                    .fill(thumbnail.isLight ? Color.black.opacity(0.2) : Color.white.opacity(0.2))
                GeometryReader { geo in
                    // Scale based on screen width vs container width
                    let scale = geo.size.width / screenFrameQuartz.width
                    
                    // Calculate position relative to the specific screen's origin
                    let relativeX = thumbnail.windowFrame.minX - screenFrameQuartz.minX
                    let relativeY = thumbnail.windowFrame.minY - screenFrameQuartz.minY
                    
                    Image(nsImage: thumbnail.image)
                        .resizable()
                        .interpolation(.high)
                        .frame(
                            width: max(1, ceil(thumbnail.windowFrame.width * scale)),
                            height: max(1, ceil(thumbnail.windowFrame.height * scale))
                        )
                        // Position logic: center of the view is placed at (x,y)
                        .position(
                            x: (relativeX * scale) + (thumbnail.windowFrame.width * scale / 2),
                            y: (relativeY * scale) + (thumbnail.windowFrame.height * scale / 2)
                        )
                        .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                        // Dim windows not on active screen
                        .opacity(isActive ? 1.0 : 0.6)
                        .saturation(isActive ? 1.0 : 0.6)
                }
            }
            .aspectRatio(screenFrameCocoa.size, contentMode: .fit)
            .frame(height: 80) // Fixed height for the thumbnail container
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(
                            isActive
                                ? (isHovered ? Color.white.opacity(1) : Color.white.opacity(0.6))
                                : Color.white.opacity(0.2), // Dim border for inactive
                            lineWidth: isActive ? 1.0 : 0.5
                        )
                    Text(thumbnail.windowTitle)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            Capsule()
                                .fill(Color.black.opacity(0.7))
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(0.1), lineWidth: 0.5)
                                )
                        )
                        .padding(6)
                        .opacity(isHovered ? 0 : 1)
                        .offset(y: isHovered ? 10 : 0)
                        .animation(AnimationConfig.quickSpring, value: isHovered)
                }
            }
            // Tiling Options Grid Overlay
            .overlay(alignment: .center) {
                if isHovered {
                    // Darker background for better visibility of grid/highlight
                    Color.black.opacity(0.4)
                        .transition(.opacity.animation(AnimationConfig.quickSpring))
                    
                    TilingGridOverlay { position in
                        onTileWindow(thumbnail.id, position)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.95)).animation(AnimationConfig.quickSpring))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            // Close Button Overlay
            .overlay(alignment: .topLeading) {
                Button(action: {
                    withAnimation(AnimationConfig.quickSpring) {
                        onCloseWindow(thumbnail.id)
                    }
                }) {
                    ZStack {
                        // Invisible larger hit target
                        Color.clear
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                        
                        Circle()
                            .fill(
                                isCloseHovered 
                                    ? Color.red 
                                    : Color.red.opacity(0.85)
                            )
                            .frame(width: 18, height: 18)
                            .shadow(color: .black.opacity(0.3), radius: 2, x: 0, y: 1)
                        
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)
                .padding(2)
                .offset(x: -6, y: -6) // Move to corner
                .scaleEffect(isHovered ? (isCloseHovered ? 1.15 : 1.0) : 0.5)
                .opacity(isHovered ? 1 : 0)
                .animation(AnimationConfig.bouncySpring, value: isHovered)
                .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isCloseHovered)
                .onHover { hovering in
                    isCloseHovered = hovering
                }
            }
        }
        .scaleEffect(isPressed ? 0.93 : (isHovered ? 1.08 : 1.0))
        .shadow(
            color: isHovered ? Color.white.opacity(0.15) : .clear,
            radius: isHovered ? 12 : 0,
            x: 0,
            y: isHovered ? 4 : 0
        )
        .rotation3DEffect(
            .degrees(isHovered ? 2 : 0),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.5
        )
        .animation(AnimationConfig.bouncySpring, value: isHovered)
        .animation(.spring(response: 0.15, dampingFraction: 0.6), value: isPressed)
        .zIndex(isHovered ? 1 : 0)
        // Expand hit area for hover to catch the overhanging button
        .padding(10)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(AnimationConfig.bouncySpring) {
                isHovered = hovering
            }
            if hovering {
                hoveredWindowTitle = thumbnail.windowTitle
                hoveredThumbnail = thumbnail
            } else {
                if hoveredWindowTitle == thumbnail.windowTitle {
                    hoveredWindowTitle = nil
                }
                if hoveredThumbnail == thumbnail {
                    hoveredThumbnail = nil
                }
            }
        }
        .padding(-10) // Restore layout size
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isPressed {
                        isPressed = true
                    }
                }
                .onEnded { _ in
                    isPressed = false
                }
        )
    }
}

private struct TilingGridOverlay: View {
    let onTile: (WindowTilingPosition) -> Void
    @State private var hoveredPosition: WindowTilingPosition?

    var body: some View {
        ZStack {
            // 1. Highlight Layer (shows the predicted window frame)
            if let hovered = hoveredPosition {
                GeometryReader { geo in
                    let frame = frameForPosition(hovered, in: geo.size)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            Color.cyan.opacity(0.66),
                        )
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                        .shadow(color: Color.blue.opacity(0.3), radius: 8)
                        // Add a smooth animation for the highlight transition
                        .animation(AnimationConfig.quickSpring, value: hoveredPosition)
                }
            }
            
            VStack(spacing: 0) {
                // Top Row
                HStack(spacing: 0) {
                    TilingZone(position: .topLeft, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .topHalf, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .topRight, hoveredPosition: $hoveredPosition, onTile: onTile)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // Middle Row
                HStack(spacing: 0) {
                    TilingZone(position: .left, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .fullScreen, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .right, hoveredPosition: $hoveredPosition, onTile: onTile)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // Bottom Row
                HStack(spacing: 0) {
                    TilingZone(position: .bottomLeft, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .bottomHalf, hoveredPosition: $hoveredPosition, onTile: onTile)
                    TilingZone(position: .bottomRight, hoveredPosition: $hoveredPosition, onTile: onTile)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
    
    func frameForPosition(_ position: WindowTilingPosition, in size: CGSize) -> CGRect {
        let width = size.width
        let height = size.height
        
        switch position {
        case .fullScreen:
            return CGRect(x: 0, y: 0, width: width, height: height)
        case .left:
            return CGRect(x: 0, y: 0, width: width / 2, height: height)
        case .right:
            return CGRect(x: width / 2, y: 0, width: width / 2, height: height)
        case .topHalf:
            return CGRect(x: 0, y: 0, width: width, height: height / 2)
        case .bottomHalf:
            return CGRect(x: 0, y: height / 2, width: width, height: height / 2)
        case .topLeft:
            return CGRect(x: 0, y: 0, width: width / 2, height: height / 2)
        case .topRight:
            return CGRect(x: width / 2, y: 0, width: width / 2, height: height / 2)
        case .bottomLeft:
            return CGRect(x: 0, y: height / 2, width: width / 2, height: height / 2)
        case .bottomRight:
            return CGRect(x: width / 2, y: height / 2, width: width / 2, height: height / 2)
        }
    }
}

private struct TilingZone: View {
    let position: WindowTilingPosition
    @Binding var hoveredPosition: WindowTilingPosition?
    let onTile: (WindowTilingPosition) -> Void
    @State private var isHovered = false

    var body: some View {
        Rectangle()
            .fill(Color.clear) // Invisible touch target
            .contentShape(Rectangle())
            .onHover { isHovering in
                withAnimation(AnimationConfig.quickSpring) {
                    isHovered = isHovering
                }
                if isHovering {
                    hoveredPosition = position
                } else if hoveredPosition == position {
                    hoveredPosition = nil
                }
            }
            .onTapGesture {
                onTile(position)
            }
    }
}

#Preview {
    ZStack {
        ThumbnailButton(
            thumbnail: WindowThumbnail(
                id: 123,
                image: NSImage(systemSymbolName: "app", accessibilityDescription: nil)!,
                windowTitle: "Test Window",
                windowFrame: CGRect(x: 100, y: 100, width: 400, height: 300),
                processID: 1,
                isLight: false
            ),
            onThumbnailClick: { _ in },
            onCloseWindow: { _ in },
            onTileWindow: { _, _ in },
            hoveredWindowTitle: .constant(nil),
            hoveredThumbnail: .constant(nil)
        )
    }
    .frame(width: 300, height: 200)
    .padding()
    .background(Color.black.opacity(0.8))
}
