import SwiftUI
import ScreenCaptureKit
import CoreMedia
import Combine

class LiveWindowStreamer: NSObject, ObservableObject, SCStreamOutput {
    @Published var currentFrame: NSImage?
    private var stream: SCStream?
    private var configuration: SCStreamConfiguration?
    private let windowID: CGWindowID
    
    init(windowID: CGWindowID) {
        self.windowID = windowID
        super.init()
    }
    
    func startStreaming(fps: Int = AppConfig.unfocusedFPS) async {
        // Stop existing stream if any
        if let existingStream = stream {
            try? await existingStream.stopCapture()
        }
        
        do {
            let availableContent = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let window = availableContent.windows.first(where: { $0.windowID == windowID }) else { return }
            
            let filter = SCContentFilter(desktopIndependentWindow: window)
            
            let config = SCStreamConfiguration()
            config.width = Int(window.frame.width)
            config.height = Int(window.frame.height)
            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
            config.queueDepth = 3
            config.showsCursor = false
            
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
        guard let stream = stream, let config = configuration else { return }
        
        Task {
            config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
            try? await stream.updateConfiguration(config)
        }
    }
    
    func stopStreaming() {
        let streamToStop = stream
        stream = nil // Clear reference immediately
        Task {
            try? await streamToStop?.stopCapture()
        }
    }
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        let context = CIContext()
        
        if let cgImage = context.createCGImage(ciImage, from: ciImage.extent) {
            let nsImage = NSImage(cgImage: cgImage, size: ciImage.extent.size)
            DispatchQueue.main.async {
                self.currentFrame = nsImage
            }
        }
    }
}

struct LiveWindowPreview: View {
    let windowID: CGWindowID
    let initialImage: NSImage
    let isHovered: Bool
    @StateObject private var streamer: LiveWindowStreamer
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject var sideBarService: SideBarService
    
    init(windowID: CGWindowID, initialImage: NSImage, isHovered: Bool) {
        self.windowID = windowID
        self.initialImage = initialImage
        self.isHovered = isHovered
        _streamer = StateObject(wrappedValue: LiveWindowStreamer(windowID: windowID))
    }
    
    var body: some View {
        Image(nsImage: streamer.currentFrame ?? initialImage)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .task {
                if sideBarService.isVisible {
                    await streamer.startStreaming(fps: isHovered ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
                }
            }
            .onChange(of: isHovered) { _, newValue in
                if sideBarService.isVisible {
                    streamer.updateFrameRate(fps: newValue ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
                }
            }
            .onChange(of: sideBarService.isVisible) { _, isVisible in
                if isVisible {
                    Task {
                        await streamer.startStreaming(fps: isHovered ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
                    }
                } else {
                    streamer.stopStreaming()
                }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .background {
                    streamer.stopStreaming()
                } else if sideBarService.isVisible {
                    // active or inactive (visible) AND sidebar is visible
                    Task {
                        await streamer.startStreaming(fps: isHovered ? AppConfig.focusedFPS : AppConfig.unfocusedFPS)
                    }
                }
            }
            .onDisappear {
                streamer.stopStreaming()
            }
    }
}

