//
//  WindowSizeCalculator.swift
//  helloapp
//
//  Created by Buddy on 18/11/25.
//

import AppKit

struct WindowSizeCalculator {
    struct Constants {
        static let iconWidth: CGFloat = 48
        static let iconSpacing: CGFloat = 8
        static let thumbnailWidth: CGFloat = 120
        static let thumbnailSpacing: CGFloat = 6
        static let horizontalPadding: CGFloat = 0  // Zero padding for edge-to-edge
        static let minWidth: CGFloat = 300
        static let rowHeight: CGFloat = 88 // 80px content + 8px padding
        static let rowSpacing: CGFloat = 4
        static let footerHeight: CGFloat = 44 // Height for quit button area
        static let minHeight: CGFloat = 200
        static let verticalPadding: CGFloat = 16
        static let screenMargin: CGFloat = 40
    }
    
    struct WindowSize {
        let width: CGFloat
        let height: CGFloat
        let position: CGPoint
    }
    
    static func calculateSize(
        appCount: Int,
        maxThumbnailCount: Int,
        screenFrame: CGRect
    ) -> WindowSize {
        let width = calculateWidth(
            maxThumbnailCount: maxThumbnailCount,
            screenFrame: screenFrame
        )
        
        let height = calculateHeight(
            appCount: appCount,
            screenFrame: screenFrame
        )
        
        let position = calculatePosition(
            height: height,
            screenFrame: screenFrame
        )
        
        return WindowSize(width: width, height: height, position: position)
    }
    
    private static func calculateWidth(
        maxThumbnailCount: Int,
        screenFrame: CGRect
    ) -> CGFloat {
        let spacingCount = max(0, maxThumbnailCount - 1)
        let thumbnailsTotalWidth = CGFloat(maxThumbnailCount) * Constants.thumbnailWidth +
            CGFloat(spacingCount) * Constants.thumbnailSpacing
        let calculatedWidth = Constants.iconWidth + Constants.iconSpacing +
            thumbnailsTotalWidth + Constants.horizontalPadding
        let maxAllowedWidth = screenFrame.width - Constants.screenMargin
        
        return max(Constants.minWidth, min(calculatedWidth, maxAllowedWidth))
    }
    
    private static func calculateHeight(
        appCount: Int,
        screenFrame: CGRect
    ) -> CGFloat {
        let maxHeight = screenFrame.height - Constants.screenMargin
        let spacingTotal = CGFloat(max(0, appCount - 1)) * Constants.rowSpacing
        let calculatedHeight = CGFloat(appCount) * Constants.rowHeight + spacingTotal + Constants.verticalPadding + Constants.footerHeight
        return min(max(Constants.minHeight, calculatedHeight), maxHeight)
    }
    
    private static func calculatePosition(
        height: CGFloat,
        screenFrame: CGRect
    ) -> CGPoint {
        let centerY = screenFrame.midY
        let newY = centerY - (height / 2)
        let clampedY = max(screenFrame.minY, min(newY, screenFrame.maxY - height))
        
        return CGPoint(x: screenFrame.minX, y: clampedY)
    }
}

