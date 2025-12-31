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
        static let thumbnailSpacing: CGFloat = 12 // Updated to match AppRowView
        static let horizontalPadding: CGFloat = 44  // Padding for row scaling (16*2 outer + 12 inner)
        static let minWidth: CGFloat = 300
        static let rowHeight: CGFloat = 108 // 92px content + 16px padding (8 top + 8 bottom)
        static let rowLabelHeight: CGFloat = 16 // Extra height for the label above the row
        static let rowSpacing: CGFloat = 0 // 0px spacing + 12px padding = 12px visual gap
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
        hasHoveredApp: Bool = false,
        isRightAligned: Bool = false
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
            width: width,
            screenFrame: screenFrame,
            isRightAligned: isRightAligned
        )
        
        return WindowSize(width: width, height: height, position: position)
    }
    
    private static func calculateWidth(
        maxThumbnailCount: Int,
        screenFrame: CGRect
    ) -> CGFloat {
        // Calculate dynamic thumbnail width based on screen aspect ratio
        // Height is fixed at 80 in AppRowView
        let aspectRatio = screenFrame.width / screenFrame.height
        let thumbnailWidth = 80 * aspectRatio
        
        let spacingCount = max(0, maxThumbnailCount - 1)
        let thumbnailsTotalWidth = CGFloat(maxThumbnailCount) * thumbnailWidth +
            CGFloat(spacingCount) * Constants.thumbnailSpacing
        let calculatedWidth = Constants.iconWidth + Constants.iconSpacing +
            thumbnailsTotalWidth + Constants.horizontalPadding
        let maxAllowedWidth = (screenFrame.width / 2) - Constants.screenMargin
        
        return max(Constants.minWidth, min(calculatedWidth, maxAllowedWidth))
    }
    
    private static func calculateHeight(
        appCount: Int,
        screenFrame: CGRect,
        hasHoveredApp: Bool
    ) -> CGFloat {
        let maxHeight = screenFrame.height - Constants.screenMargin
        let spacingTotal = CGFloat(max(0, appCount - 1)) * Constants.rowSpacing
        
        // Removed expansion height since we removed the hover title
        let expansionHeight: CGFloat = 0
        
        // Added topPadding to accommodate the first row's floating title
        // Added extra buffer (20) to prevent last row cutoff
        let calculatedHeight = CGFloat(appCount) * Constants.rowHeight + spacingTotal + Constants.verticalPadding + Constants.topPadding + expansionHeight + 20
        return min(max(Constants.minHeight, calculatedHeight), maxHeight)
    }
    
    private static func calculatePosition(
        height: CGFloat,
        width: CGFloat,
        screenFrame: CGRect,
        isRightAligned: Bool
    ) -> CGPoint {
        let centerY = screenFrame.midY
        let newY = centerY - (height / 2)
        let clampedY = max(screenFrame.minY, min(newY, screenFrame.maxY - height))
        
        let x = isRightAligned ? screenFrame.maxX - width : screenFrame.minX
        
        return CGPoint(x: x, y: clampedY)
    }
}

