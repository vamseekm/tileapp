import SwiftUI
import ScreenCaptureKit
import CoreMedia
import Combine

@MainActor
class LiveWindowStreamer: NSObject, ObservableObject, SCStreamOutput {
    @Published var currentFrame: NSImage?
    private var stream: SCStream?
    private var configuration: SCStreamConfiguration?
    private let windowID: CGWindowID
    private let context = CIContext()
    private var lastFPS: Int = AppConfig.unfocusedFPS
    private var isAppHidden: Bool = false
    private var lastCapturedSize: CGSize = .zero
    
    init(windowID: CGWindowID) {
        self.windowID = windowID
        super.init()
        
        // Check initial state if possible, or assume visible until notification
        if NSApp.isHidden {
            self.isAppHidden = true
        }
        
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppHidden), name: NSApplication.didHideNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppUnhidden), name: NSApplication.didUnhideNotification, object: nil)
    }
    
    func startStreaming(fps: Int = AppConfig.unfocusedFPS) async {
        self.lastFPS = fps
        
        if isAppHidden {
            return
        }
        
        // Stop existing stream if any
        if let existingStream = stream {
            try? await existingStream.stopCapture()
            self.stream = nil
        }
        
        do {
            let availableContent = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let window = availableContent.windows.first(where: { $0.windowID == windowID }) else { return }
            
            let filter = SCContentFilter(desktopIndependentWindow: window)
            
            let config = SCStreamConfiguration()
            
            // Optimize resolution:
            // If high-res needed (hovered/large preview), use native window size or a larger target.
            // If unfocused (small thumbnail), scale down.
            // We can infer need based on FPS or separate param, but FPS is a good proxy for "active interest"
            
            let isHighQuality = fps >= AppConfig.focusedFPS
            
            let targetWidth: Int
            let targetHeight: Int
            
            if isHighQuality {
                // Use native resolution (or at least higher than thumbnail) for large preview
                // Capture at 1x scale of the window to avoid blurriness on large displays
                // Assuming standard retina 2x, we might want to capture at a reasonable cap if window is huge
                targetWidth = Int(window.frame.width)
                targetHeight = Int(window.frame.height)
            } else {
                // Thumbnail optimized
                let thumbHeight: CGFloat = 300
                let aspectRatio = window.frame.width / window.frame.height
                targetWidth = Int(thumbHeight * aspectRatio)
                targetHeight = Int(thumbHeight)
            }
            
            // Store the captured size for change detection
            lastCapturedSize = CGSize(width: targetWidth, height: targetHeight)
            
            config.width = targetWidth
            config.height = targetHeight
            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
            config.queueDepth = 3
            config.showsCursor = false
            config.pixelFormat = kCVPixelFormatType_32BGRA
            config.colorSpaceName = CGColorSpace.sRGB
            
            self.configuration = config
            
            let stream = SCStream(filter: filter, configuration: config, delegate: nil)
            try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: DispatchQueue.global(qos: .userInteractive))
            
            try await stream.startCapture()
            self.stream = stream
            
        } catch {
            print("Failed to start live stream: \(error)")
        }
    }
    
    /// Restarts streaming if the window frame has changed significantly
    func handleWindowFrameChange(newFrame: CGRect) async {
        let isHighQuality = lastFPS >= AppConfig.focusedFPS
        
        let expectedWidth: CGFloat
        let expectedHeight: CGFloat
        
        if isHighQuality {
            expectedWidth = newFrame.width
            expectedHeight = newFrame.height
        } else {
            let thumbHeight: CGFloat = 300
            let aspectRatio = newFrame.width / newFrame.height
            expectedWidth = thumbHeight * aspectRatio
            expectedHeight = thumbHeight
        }
        
        // Check if size changed significantly (more than 10% difference)
        let widthDiff = abs(expectedWidth - lastCapturedSize.width) / max(lastCapturedSize.width, 1)
        let heightDiff = abs(expectedHeight - lastCapturedSize.height) / max(lastCapturedSize.height, 1)
        
        if widthDiff > 0.1 || heightDiff > 0.1 {
            print("LiveWindowStreamer: Window frame changed significantly, restarting stream")
            await startStreaming(fps: lastFPS)
        }
    }
    
    func updateFrameRate(fps: Int) {
        self.lastFPS = fps
        if isAppHidden { return }
        
        guard let stream = stream, let config = configuration else { return }
        
        Task {
            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
            try? await stream.updateConfiguration(config)
        }
    }
    
    func stopStreaming() {
        let streamToStop = stream
        stream = nil // Clear reference immediately
        configuration = nil // Also clear config
        
        Task {
            if let streamToStop = streamToStop {
                print("LiveWindowStreamer: Stopping stream for window \(self.windowID)")
                try? await streamToStop.stopCapture()
            }
        }
    }
    
    @objc private func handleAppHidden() {
        isAppHidden = true
        stopStreaming()
    }
    
    @objc private func handleAppUnhidden() {
        isAppHidden = false
        Task {
            await startStreaming(fps: lastFPS)
        }
    }
    
    nonisolated func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        
        // Reuse the existing CIContext instead of creating a new one every frame
        // Accessing 'context' (let property) is safe from nonisolated context
        if let cgImage = context.createCGImage(ciImage, from: ciImage.extent) {
            let nsImage = NSImage(cgImage: cgImage, size: ciImage.extent.size)
            Task { @MainActor in
                self.currentFrame = nsImage
            }
        }
    }
}

struct LiveWindowPreview: View {
    let windowID: CGWindowID
    let initialImage: NSImage
    let isHovered: Bool
    let windowFrame: CGRect?
    let windowTitle: String?
    
    @StateObject private var streamer: LiveWindowStreamer
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject var sideBarService: SideBarService
    
    @State private var hasAppeared = false
    @State private var imageOpacity: Double = 0
    
    init(windowID: CGWindowID, initialImage: NSImage, isHovered: Bool, windowFrame: CGRect? = nil, windowTitle: String? = nil) {
        self.windowID = windowID
        self.initialImage = initialImage
        self.isHovered = isHovered
        self.windowFrame = windowFrame
        self.windowTitle = windowTitle
        _streamer = StateObject(wrappedValue: LiveWindowStreamer(windowID: windowID))
    }
    
    private var displayImage: NSImage {
        streamer.currentFrame ?? initialImage
    }
    
    var body: some View {
        // Current frame with smooth transition
        Image(nsImage: displayImage)
            .resizable()
            .ignoresSafeArea()
            .opacity(imageOpacity)
        .overlay(alignment: .bottomTrailing) {
            if let frame = windowFrame {
                WindowPositionView(windowFrame: frame, windowTitle: windowTitle)
                    .frame(width: 140) // Fixed width for mini-map, height auto-scales
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Material.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
                            )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .padding(12)
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(x: hasAppeared ? 0 : 20, y: hasAppeared ? 0 : 20)
                    .animation(AnimationConfig.smoothSpring.delay(0.2), value: hasAppeared)
            }
        }
        .onAppear {
            withAnimation(AnimationConfig.smoothSpring) {
                hasAppeared = true
                imageOpacity = 1
            }
        }
        .task {
            await streamer.startStreaming(fps: isHovered ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
        }
        .onChange(of: isHovered) { _, newValue in
            streamer.updateFrameRate(fps: newValue ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
        }
        .onChange(of: windowFrame) { _, newFrame in
            // Restart stream if window frame changed significantly (e.g., after tiling)
            if let newFrame = newFrame {
                Task {
                    await streamer.handleWindowFrameChange(newFrame: newFrame)
                }
            }
        }
        .onChange(of: streamer.currentFrame) { _, newFrame in
            // Keep smooth frame updates
            if newFrame != nil {
                withAnimation(.easeInOut(duration: 0.08)) {
                    imageOpacity = 1
                }
            }
        }
        .onDisappear {
            streamer.stopStreaming()
        }
    }
}

// MARK: - Preview Loading State
struct PreviewLoadingView: View {
    @State private var rotation: Double = 0
    @State private var pulseScale: CGFloat = 1.0
    
    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black.opacity(0.3))
            
            // Loading indicator
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.2), lineWidth: 3)
                        .frame(width: 40, height: 40)
                    
                    Circle()
                        .trim(from: 0, to: 0.3)
                        .stroke(
                            LinearGradient(
                                colors: [.blue, .cyan],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            style: StrokeStyle(lineWidth: 3, lineCap: .round)
                        )
                        .frame(width: 40, height: 40)
                        .rotationEffect(.degrees(rotation))
                }
                .scaleEffect(pulseScale)
                
                Text("Loading preview...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 1).repeatForever(autoreverses: false)) {
                rotation = 360
            }
            withAnimation(.easeInOut(duration: 1).repeatForever(autoreverses: true)) {
                pulseScale = 1.1
            }
        }
    }
}
