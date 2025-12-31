import SwiftUI

struct WindowPositionView: View {
    let windowFrame: CGRect
    let windowTitle: String?

    @State private var animatedFrame: CGRect = .zero
    @State private var hasAppeared = false

    private static let inset: CGFloat = 6

    private var targetScreenInfo: (frame: CGRect, screenFrameQuartz: CGRect) {
        let screen = NSScreen.screens.first { screen in
            CoordinateUtilities.isWindow(windowFrame, on: screen)
        } ?? NSScreen.main ?? NSScreen.screens[0]

        let screenFrameQuartz = CoordinateUtilities.convertCocoaToQuartz(
            rect: screen.frame,
            primaryScreenHeight: CoordinateUtilities.primaryScreenHeight
        )

        return (screen.frame, screenFrameQuartz)
    }

    var body: some View {
        let (screenFrameCocoa, screenFrameQuartz) = targetScreenInfo

        // Outer container with padding creates the "frame" effect
        GeometryReader { geo in
            let inset = Self.inset
            let innerWidth = geo.size.width - (inset * 2)
            let innerHeight = geo.size.height - (inset * 2)

            // Scale based on inner area
            let scale = innerWidth / screenFrameQuartz.width

            // Calculate position relative to the screen's origin
            let relativeX = animatedFrame.minX - screenFrameQuartz.minX
            let relativeY = animatedFrame.minY - screenFrameQuartz.minY

            // Indicator size (scaled)
            let indicatorWidth = max(4, animatedFrame.width * scale)
            let indicatorHeight = max(4, animatedFrame.height * scale)

            // Position within inner area, then offset by inset
            let posX = inset + (relativeX * scale) + (indicatorWidth / 2)
            let posY = inset + (relativeY * scale) + (indicatorHeight / 2)

            // Window indicator - simple rectangle, no rounded corners
            Rectangle()
                .fill(Color.accentColor.opacity(0.6))
                .frame(width: indicatorWidth, height: indicatorHeight)
                .position(x: posX, y: posY)
                .scaleEffect(hasAppeared ? 1.0 : 0.8)
                .opacity(hasAppeared ? 1.0 : 0)
        }
        .aspectRatio(screenFrameCocoa.size, contentMode: .fit)
        .onAppear {
            animatedFrame = windowFrame
            withAnimation(AnimationConfig.bouncySpring.delay(0.1)) {
                hasAppeared = true
            }
        }
        .onChange(of: windowFrame) { _, newFrame in
            withAnimation(AnimationConfig.smoothSpring) {
                animatedFrame = newFrame
            }
        }
    }
}

// MARK: - Mini Map with Animated Position
struct AnimatedMiniMap: View {
    let windowFrame: CGRect
    let screenFrame: CGRect

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulseScale: CGFloat = 1.0
    
    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / screenFrame.width
            let relativeX = windowFrame.minX - screenFrame.minX
            let relativeY = windowFrame.minY - screenFrame.minY
            
            ZStack {
                // Screen outline
                RoundedRectangle(cornerRadius: 4)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                
                // Window position indicator
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.6))
                    .frame(
                        width: max(4, windowFrame.width * scale),
                        height: max(4, windowFrame.height * scale)
                    )
                    .position(
                        x: (relativeX * scale) + (windowFrame.width * scale / 2),
                        y: (relativeY * scale) + (windowFrame.height * scale / 2)
                    )
                    .scaleEffect(pulseScale)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                            pulseScale = 1.05
                        }
                    }
            }
        }
        .aspectRatio(screenFrame.size, contentMode: .fit)
    }
}
