import SwiftUI

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    var body: some View {
        GeometryReader { geometry in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(thumbnails) { thumbnail in
                        ThumbnailButton(
                            thumbnail: thumbnail,
                            onThumbnailClick: onThumbnailClick,
                            onCloseWindow: onCloseWindow,
                            onTileWindow: onTileWindow,
                            hoveredWindowTitle: $hoveredWindowTitle,
                            hoveredThumbnail: $hoveredThumbnail
                        )
                        .transition(.opacity.combined(with: .scale))
                    }
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 6)
                .frame(minWidth: geometry.size.width, alignment: sideBarService.position == .right ? .trailing : .leading)
            }
        }
        .frame(height: 92)
    }
}

