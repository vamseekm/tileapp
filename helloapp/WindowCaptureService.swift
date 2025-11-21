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
        let size = window.frame.size
        let windowTitle = window.title ?? "Untitled Window"
        let windowFrame = window.frame
        
        let filter = SCContentFilter(desktopIndependentWindow: window)
        let config = createStreamConfiguration(size: size)
        
        let stream = SCStream(filter: filter, configuration: config, delegate: nil)
        let output = WindowCaptureOutput()
        
        try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: nil)
        try await stream.startCapture()
        
        // Wait for frame capture
        try await Task.sleep(nanoseconds: 100_000_000) // 0.1 seconds
        
        guard let image = output.lastFrame else {
            try? await stream.stopCapture()
            return nil
        }
        
        // Stop the stream before returning
        try? await stream.stopCapture()
        
        let isLight = calculateBrightness(for: image) > 0.5
        
        return WindowThumbnail(
            id: window.windowID,
            image: image,
            windowTitle: windowTitle,
            windowFrame: windowFrame,
            processID: processID,
            isLight: isLight
        )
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

