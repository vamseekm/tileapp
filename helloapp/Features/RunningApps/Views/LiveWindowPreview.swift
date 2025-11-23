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
    
    init(windowID: CGWindowID, initialImage: NSImage, isHovered: Bool, windowFrame: CGRect? = nil, windowTitle: String? = nil) {
        self.windowID = windowID
        self.initialImage = initialImage
        self.isHovered = isHovered
        self.windowFrame = windowFrame
        self.windowTitle = windowTitle
        _streamer = StateObject(wrappedValue: LiveWindowStreamer(windowID: windowID))
    }
    
    var body: some View {
        Image(nsImage: streamer.currentFrame ?? initialImage)
            .resizable()
            .ignoresSafeArea()
            .overlay(alignment: .bottomTrailing) {
                if let frame = windowFrame {
                    WindowPositionView(windowFrame: frame, windowTitle: windowTitle)
                        .frame(width: 140) // Fixed width for mini-map, height auto-scales
                        .background(Material.ultraThinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .padding(12)
                        .shadow(radius: 4)
                }
            }
            .task {
                await streamer.startStreaming(fps: isHovered ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
            }
            .onChange(of: isHovered) { newValue in
                streamer.updateFrameRate(fps: newValue ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
            }
            .onDisappear {
                streamer.stopStreaming()
            }
    }
}

