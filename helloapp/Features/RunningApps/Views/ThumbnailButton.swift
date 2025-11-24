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
                        .shadow(color: isHovered ? Color.white.opacity(0.5) : Color.clear, radius: isHovered ? 4 : 0)
                    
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
            // Tiling Options Overlay
            .overlay(alignment: .center) {
                if isHovered {
                    VStack(spacing: 4) {
                        // Top Row
                        HStack(spacing: 4) {
                            TileOptionButton(iconName: "rectangle.inset.topleft.filled", action: { onTileWindow(thumbnail.id, .topLeft) })
                            TileOptionButton(iconName: "rectangle.tophalf.inset.filled", action: { onTileWindow(thumbnail.id, .topHalf) })
                            TileOptionButton(iconName: "rectangle.inset.topright.filled", action: { onTileWindow(thumbnail.id, .topRight) })
                        }
                        
                        // Middle Row
                        HStack(spacing: 4) {
                            TileOptionButton(iconName: "rectangle.lefthalf.inset.filled", action: { onTileWindow(thumbnail.id, .left) })
                            TileOptionButton(iconName: "rectangle.inset.filled", action: { onTileWindow(thumbnail.id, .fullScreen) })
                            TileOptionButton(iconName: "rectangle.righthalf.inset.filled", action: { onTileWindow(thumbnail.id, .right) })
                        }
                        
                        // Bottom Row
                        HStack(spacing: 4) {
                            TileOptionButton(iconName: "rectangle.inset.bottomleft.filled", action: { onTileWindow(thumbnail.id, .bottomLeft) })
                            TileOptionButton(iconName: "rectangle.bottomhalf.inset.filled", action: { onTileWindow(thumbnail.id, .bottomHalf) })
                            TileOptionButton(iconName: "rectangle.inset.bottomright.filled", action: { onTileWindow(thumbnail.id, .bottomRight) })
                        }
                    }
                    .padding(6)
                    .background(Material.ultraThinMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .shadow(radius: 4)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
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
        .onTapGesture {
            isPressed = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPressed = false
                onThumbnailClick(thumbnail.id)
            }
        }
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
