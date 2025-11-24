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
                RoundedRectangle(cornerRadius: 4)
                    .fill(thumbnail.isLight ? Color.black.opacity(0.6) : Color.white.opacity(0.2))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(thumbnail.isLight ? Color.white.opacity(0.2) : Color.black.opacity(0.2), lineWidth: 1)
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
                }
            }
            .aspectRatio(screenFrameCocoa.size, contentMode: .fit)
            .frame(height: 80) // Fixed height for the thumbnail container
            .background(Color.black.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isHovered ? Color.white.opacity(0.9) : Color.white.opacity(0.6), lineWidth: 1)
                    
                    Text(thumbnail.windowTitle)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(4)
                        .background(Color.black.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .padding(4)
                        .opacity(isHovered ? 0 : 1) // Hide title when hovered to show options
                }
            }
            // Tiling Options Grid Overlay
            .overlay(alignment: .center) {
                if isHovered {
                    // Darker background for better visibility of grid/highlight
                    Color.black.opacity(0.3)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    
                    TilingGridOverlay { position in
                        onTileWindow(thumbnail.id, position)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
            // Close Button Overlay
            .overlay(alignment: .topLeading) {
                if isHovered {
                    Button(action: {
                        onCloseWindow(thumbnail.id)
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 16, height: 16)
                            .background(Color.red.opacity(0.8))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(2)
                    .offset(x: -6, y: -6)
                    .onHover { hovering in
                        isCloseHovered = hovering
                    }
                    .scaleEffect(isCloseHovered ? 1.1 : 1.0)
                    .transition(.scale.animation(.spring(response: 0.3, dampingFraction: 0.7)))
                }
            }
        }
        .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
        .animation(.easeInOut(duration: 0.1), value: isPressed)
        .zIndex(isHovered ? 1 : 0)
        .onHover { hovering in
            isHovered = hovering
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
                        .fill(Color.blue.opacity(0.4))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.blue.opacity(0.8), lineWidth: 1.5)
                        )
                        .frame(width: frame.width, height: frame.height)
                        .position(x: frame.midX, y: frame.midY)
                        // Add a smooth animation for the highlight transition
                        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: hoveredPosition)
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
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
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

    var body: some View {
        Rectangle()
            .fill(Color.clear) // Invisible touch target
            .contentShape(Rectangle())
            .onHover { isHovering in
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
}
