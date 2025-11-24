import SwiftUI

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    private var orderedThumbnails: [WindowThumbnail] {
        sideBarService.position == .right ? Array(thumbnails.reversed()) : thumbnails
    }
    
    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(orderedThumbnails) { thumbnail in
                            ThumbnailButton(
                                thumbnail: thumbnail,
                                onThumbnailClick: onThumbnailClick,
                                onCloseWindow: onCloseWindow,
                                onTileWindow: onTileWindow,
                                hoveredWindowTitle: $hoveredWindowTitle,
                                hoveredThumbnail: $hoveredThumbnail
                            )
                            .id(thumbnail.id)
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale),
                                removal: .opacity.combined(with: .scale)
                            ))
                        }
                    }
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: thumbnails.map { $0.id })
                    .padding(.top, 16)
                    .padding(.bottom, 4)
                    .padding(.horizontal, 16)
                    .frame(minWidth: geometry.size.width, alignment: sideBarService.position == .right ? .trailing : .leading)
                }
                .onChange(of: thumbnails.map { "\($0.id)-\($0.windowFrame.origin.x)-\($0.windowFrame.origin.y)-\($0.windowFrame.width)-\($0.windowFrame.height)" }) { _, _ in
                    // Scroll to show the first (most recent) thumbnail after updates
                    if let firstThumbnail = thumbnails.first {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            proxy.scrollTo(firstThumbnail.id, anchor: sideBarService.position == .right ? .trailing : .leading)
                        }
                    }
                }
            }
        }
        .frame(height: 100)
    }
}

