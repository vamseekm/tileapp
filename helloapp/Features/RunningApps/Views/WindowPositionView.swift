import SwiftUI

struct WindowPositionView: View {
    let windowFrame: CGRect
    let windowTitle: String?
    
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
                // Screen Background
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.black.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                    )
                
                // Window Indicator
                let scale = geo.size.width / screenFrameQuartz.width
                let relativeX = windowFrame.minX - screenFrameQuartz.minX
                let relativeY = windowFrame.minY - screenFrameQuartz.minY
                
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.blue.opacity(0.6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 2)
                            .stroke(Color.white, lineWidth: 1)
                    )
                    .frame(
                        width: max(2, windowFrame.width * scale),
                        height: max(2, windowFrame.height * scale)
                    )
                    .position(
                        x: (relativeX * scale) + (windowFrame.width * scale / 2),
                        y: (relativeY * scale) + (windowFrame.height * scale / 2)
                    )
            }
        }
        .aspectRatio(screenFrameCocoa.size, contentMode: .fit)
    }
    
    private func screenFrameQuartzHeight(cocoaFrame: CGRect) -> CGFloat {
        return cocoaFrame.height
    }
}

