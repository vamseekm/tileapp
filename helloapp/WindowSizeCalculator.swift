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
        static let horizontalPadding: CGFloat = 24  // Padding for row scaling (12 * 2)
        static let minWidth: CGFloat = 300
        static let rowHeight: CGFloat = 88 // 80px content + 8px padding
        static let rowLabelHeight: CGFloat = 16 // Extra height for the label above the row
        static let rowSpacing: CGFloat = 4
        static let footerHeight: CGFloat = 44 // Height for quit button area
        static let titleHeaderHeight: CGFloat = 28 // Height for hover title header (24px height + 4px padding)
        static let minHeight: CGFloat = 200
        static let verticalPadding: CGFloat = 16
        static let topPadding: CGFloat = 16 // Extra top padding to accommodate floating titles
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
        screenFrame: CGRect,
        hasHoveredApp: Bool = false
    ) -> WindowSize {
        let width = calculateWidth(
            maxThumbnailCount: maxThumbnailCount,
            screenFrame: screenFrame
        )
        
        let height = calculateHeight(
            appCount: appCount,
            screenFrame: screenFrame,
            hasHoveredApp: hasHoveredApp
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
        screenFrame: CGRect,
        hasHoveredApp: Bool
    ) -> CGFloat {
        let maxHeight = screenFrame.height - Constants.screenMargin
        let spacingTotal = CGFloat(max(0, appCount - 1)) * Constants.rowSpacing
        
        // If an app is hovered, one row expands by roughly the title height + spacing + padding increase
        // Title (14) + Spacing (4) + Padding Delta (12) + Alignment Offset (~20) = ~50pt expansion
        // We deliberately over-expand slightly to ensuring the "magnify" effect lifts the top enough to keep the icon stable vertically
        let expansionHeight: CGFloat = hasHoveredApp ? 50 : 0
        
        // Added topPadding to accommodate the first row's floating title
        let calculatedHeight = CGFloat(appCount) * Constants.rowHeight + spacingTotal + Constants.verticalPadding + Constants.topPadding + expansionHeight // Removed footerHeight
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

