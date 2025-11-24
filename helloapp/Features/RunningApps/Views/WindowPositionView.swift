import SwiftUI

struct WindowPositionView: View {
    let windowFrame: CGRect
    let windowTitle: String?
    
    @State private var animatedFrame: CGRect = .zero
    @State private var hasAppeared = false
    
    private var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 1080
    }
    
    private var targetScreenInfo: (frame: CGRect, visibleFrame: CGRect) {
        let windowCenter = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        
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
        
        // We need Quartz coordinates for the screen frame
        let quartzY = primaryScreenHeight - (screenFrameCocoa.origin.y + screenFrameCocoa.height)
        let screenFrameQuartz = CGRect(
            x: screenFrameCocoa.origin.x,
            y: quartzY,
            width: screenFrameCocoa.width,
            height: screenFrameQuartzHeight(cocoaFrame: screenFrameCocoa)
        )
        
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // Screen Background with subtle gradient
                RoundedRectangle(cornerRadius: 4)
                    .fill(
                        LinearGradient(
                            colors: [Color.black.opacity(0.7), Color.black.opacity(0.5)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    )
                
                // Window Indicator with smooth animation
                let scale = geo.size.width / screenFrameQuartz.width
                let relativeX = animatedFrame.minX - screenFrameQuartz.minX
                let relativeY = animatedFrame.minY - screenFrameQuartz.minY
                
                ZStack {
                    // Glow effect
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.blue.opacity(0.3))
                        .blur(radius: 4)
                        .frame(
                            width: max(4, animatedFrame.width * scale + 4),
                            height: max(4, animatedFrame.height * scale + 4)
                        )
                    
                    // Main indicator
                    RoundedRectangle(cornerRadius: 2)
                        .fill(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.8), Color.cyan.opacity(0.6)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .stroke(Color.white.opacity(0.9), lineWidth: 1)
                        )
                        .frame(
                            width: max(2, animatedFrame.width * scale),
                            height: max(2, animatedFrame.height * scale)
                        )
                        .shadow(color: Color.blue.opacity(0.5), radius: 3)
                }
                .position(
                    x: (relativeX * scale) + (animatedFrame.width * scale / 2),
                    y: (relativeY * scale) + (animatedFrame.height * scale / 2)
                )
                .scaleEffect(hasAppeared ? 1.0 : 0.8)
                .opacity(hasAppeared ? 1.0 : 0)
            }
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
    
    private func screenFrameQuartzHeight(cocoaFrame: CGRect) -> CGFloat {
        return cocoaFrame.height
    }
}

// MARK: - Mini Map with Animated Position
struct AnimatedMiniMap: View {
    let windowFrame: CGRect
    let screenFrame: CGRect
    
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
                    .fill(Color.blue.opacity(0.6))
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
                        withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                            pulseScale = 1.05
                        }
                    }
            }
        }
        .aspectRatio(screenFrame.size, contentMode: .fit)
    }
}
