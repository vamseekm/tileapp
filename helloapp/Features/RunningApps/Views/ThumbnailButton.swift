import SwiftUI

struct ThumbnailButton: View {
    let thumbnail: WindowThumbnail
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @State private var isPressed = false
    @State private var isHovered = false
    @State private var isCloseHovered = false
    @State private var closeButtonScale: CGFloat = 0
    
    private var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 1080
    }
    
    private var targetScreenInfo: (frame: CGRect, visibleFrame: CGRect) {
        let windowCenter = CGPoint(x: thumbnail.windowFrame.midX, y: thumbnail.windowFrame.midY)
        
        // Try to find which screen the window is on
        let screen = NSScreen.screens.first { screen in
            let cocoaFrame = screen.frame
            // Convert Cocoa frame to Quartz for comparison with windowCenter
            // Quartz Y = PrimaryScreenHeight - (Cocoa Y + Cocoa Height)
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
                RoundedRectangle(cornerRadius: 6)
                    .fill(thumbnail.isLight ? Color.black.opacity(0.6) : Color.white.opacity(0.2))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(
                                isHovered 
                                    ? Color.white.opacity(0.4) 
                                    : (thumbnail.isLight ? Color.white.opacity(0.15) : Color.black.opacity(0.15)),
                                lineWidth: isHovered ? 1.5 : 1
                            )
                    )
                
                // Window Preview positioned relatively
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
                }
            }
            .aspectRatio(screenFrameCocoa.size, contentMode: .fit)
            .frame(height: 80) // Fixed height for the thumbnail container
            .background(Color.black.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(
                            isHovered 
                                ? Color.white.opacity(0.9) 
                                : Color.white.opacity(0.5),
                            lineWidth: isHovered ? 2 : 1
                        )
                    
                    // Window title label with smooth animation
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
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .transition(.opacity.animation(AnimationConfig.quickSpring))
                    
                    TilingGridOverlay { position in
                        onTileWindow(thumbnail.id, position)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .transition(.opacity.combined(with: .scale(scale: 0.95)).animation(AnimationConfig.quickSpring))
                }
            }
            // Close Button Overlay
            .overlay(alignment: .topLeading) {
                Button(action: {
                    withAnimation(AnimationConfig.quickSpring) {
                        onCloseWindow(thumbnail.id)
                    }
                }) {
                    ZStack {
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
                .offset(x: -6, y: -6)
                .scaleEffect(isHovered ? (isCloseHovered ? 1.15 : 1.0) : 0.001)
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
                            LinearGradient(
                                colors: [Color.blue.opacity(0.5), Color.cyan.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                        )
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                        .shadow(color: Color.blue.opacity(0.3), radius: 8)
                        // Add a smooth animation for the highlight transition
                        .animation(AnimationConfig.quickSpring, value: hoveredPosition)
                }
            }
            
            // 2. Grid Lines Layer
            GeometryReader { geo in
                Path { path in
                    // Vertical line (center)
                    path.move(to: CGPoint(x: geo.size.width / 2, y: 0))
                    path.addLine(to: CGPoint(x: geo.size.width / 2, y: geo.size.height))
                    
                    // Horizontal line (center)
                    path.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                    path.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                }
                .stroke(Color.white.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            
            // 3. Interaction Layer (Invisible Grid)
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
            .overlay(
                // Subtle feedback on each zone
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.white.opacity(isHovered ? 0.2 : 0), lineWidth: 1)
                    .padding(2)
            )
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
                image: NSImage(systemSymbolName: "star.fill", accessibilityDescription: nil)!,
                windowTitle: "Test Window",
                windowFrame: CGRect(x: 100, y: 100, width: 400, height: 300),
                processID: 1,
                isLight: true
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
