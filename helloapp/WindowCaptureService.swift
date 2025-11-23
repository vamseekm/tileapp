//
//  WindowCaptureService.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit
import ScreenCaptureKit
import CoreMedia
import CoreVideo
import CoreImage

// Helper classes for SCStream fallback (macOS < 14)
class WindowCaptureOutput: NSObject, SCStreamOutput {
    var lastFrame: NSImage?
    private static let context = CIContext()
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        
        if let cgImage = WindowCaptureOutput.context.createCGImage(ciImage, from: ciImage.extent) {
            self.lastFrame = NSImage(cgImage: cgImage, size: ciImage.extent.size)
        }
    }
}

class WindowCaptureDelegate: NSObject, SCStreamDelegate {
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("WindowCaptureDelegate: Stream stopped with error: \(error.localizedDescription)")
    }
}

struct WindowCaptureService {
    /// Captures thumbnails for all windows of an app
    static func captureThumbnails(
        for app: RunningApp
    ) async throws -> [WindowThumbnail] {
        let availableContent = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        )
        let appWindows = availableContent.windows.filter { window in
            window.owningApplication?.processID == app.processIdentifier
        }
        
        var thumbnails: [WindowThumbnail] = []
        
        for window in appWindows {
            let size = window.frame.size
            if size.width < 50 || size.height < 50 {
                continue
            }
            
            if let thumbnail = try? await captureWindowThumbnail(window: window, processID: app.processIdentifier) {
                thumbnails.append(thumbnail)
            }
        }
        
        return thumbnails
    }
    
    /// Captures thumbnails for a specific list of windows (Batch mode)
    static func captureThumbnails(
        windowIDs: [CGWindowID],
        processID: pid_t
    ) async throws -> [WindowThumbnail] {
        let availableContent = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        )
        
        let targetWindows = availableContent.windows.filter { windowIDs.contains($0.windowID) }
        
        var thumbnails: [WindowThumbnail] = []
        
        for window in targetWindows {
            let size = window.frame.size
            if size.width < 50 || size.height < 50 {
                continue
            }
            
            if let thumbnail = try? await captureWindowThumbnail(window: window, processID: processID) {
                thumbnails.append(thumbnail)
            }
        }
        
        return thumbnails
    }
    
    /// Captures thumbnail for a single window
    static func captureThumbnail(
        windowID: CGWindowID,
        processID: pid_t
    ) async throws -> WindowThumbnail? {
        let availableContent = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        )
        
        guard let window = availableContent.windows.first(where: { $0.windowID == windowID }) else {
            return nil
        }
        
        let size = window.frame.size
        if size.width < 50 || size.height < 50 {
            return nil
        }
        
        return try await captureWindowThumbnail(window: window, processID: processID)
    }
    
    private static func captureWindowThumbnail(
        window: SCWindow,
        processID: pid_t
    ) async throws -> WindowThumbnail? {
        let windowTitle = window.title ?? "Untitled Window"
        let windowFrame = window.frame
        
        var image: NSImage?
        
        if #available(macOS 14.0, *) {
            // Use SCScreenshotManager for macOS 14+
            // Important: Use SCStreamConfiguration with 'capture' semantics, not stream.
            // SCScreenshotManager.captureImage is the correct API to avoid the persistent indicator.
            
            let filter = SCContentFilter(desktopIndependentWindow: window)
            let config = SCStreamConfiguration()
            config.width = Int(windowFrame.width)
            config.height = Int(windowFrame.height)
            config.showsCursor = false
            config.pixelFormat = kCVPixelFormatType_32BGRA
            config.colorSpaceName = CGColorSpace.sRGB
            
            // Explicitly set capture related properties to ensure system knows this is a single shot
            config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
            config.queueDepth = 1
            
            do {
                let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                image = NSImage(cgImage: cgImage, size: windowFrame.size)
            } catch {
                print("WindowCaptureService: SCScreenshotManager failed: \(error.localizedDescription)")
            }
        }
        
        // Fallback to SCStream for older macOS or if SCScreenshotManager failed
        // NOTE: SCStream WILL trigger the purple icon on older macOS.
        if image == nil {
            image = try await captureWithStream(window: window)
        }
        
        guard let finalImage = image else { return nil }
        
        let isLight = calculateBrightness(for: finalImage) > 0.5
        
        return WindowThumbnail(
            id: window.windowID,
            image: finalImage,
            windowTitle: windowTitle,
            windowFrame: windowFrame,
            processID: processID,
            isLight: isLight
        )
    }
    
    private static func captureWithStream(window: SCWindow) async throws -> NSImage? {
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = createStreamConfiguration(size: window.frame.size)
        
        let stream = SCStream(filter: filter, configuration: config, delegate: WindowCaptureDelegate())
        let output = WindowCaptureOutput()
        
        // Use a dedicated serial queue for frame processing
        let queue = DispatchQueue(label: "com.helloapp.windowcapture", qos: .userInteractive)
        
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: queue)
        try await stream.startCapture()
        
        // Wait for frame capture
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        let capturedImage = output.lastFrame
        
        try? await stream.stopCapture()
        return capturedImage
    }
    
    private static func calculateBrightness(for image: NSImage) -> CGFloat {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return 0 }
        
        // Resize to small size for performance
        let width = 50
        let height = 50
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitsPerComponent = 8
        
        var rawData = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        
        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return 0 }
        
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        var totalBrightness: CGFloat = 0
        var pixelCount = 0
        
        for y in 0..<height {
            for x in 0..<width {
                let byteIndex = (bytesPerRow * y) + (x * bytesPerPixel)
                let r = CGFloat(rawData[byteIndex]) / 255.0
                let g = CGFloat(rawData[byteIndex + 1]) / 255.0
                let b = CGFloat(rawData[byteIndex + 2]) / 255.0
                
                // Luminance formula
                let brightness = (0.299 * r) + (0.587 * g) + (0.114 * b)
                totalBrightness += brightness
                pixelCount += 1
            }
        }
        
        return pixelCount > 0 ? totalBrightness / CGFloat(pixelCount) : 0
    }
    
    private static func createStreamConfiguration(size: CGSize) -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        
        // Scale down for thumbnail
        let targetHeight: CGFloat = 900
        let ratio = size.width / size.height
        let targetWidth = targetHeight * ratio
        
        config.width = Int(targetWidth)
        config.height = Int(targetHeight)
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        config.queueDepth = 1
        config.showsCursor = false
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        return config
    }
}
