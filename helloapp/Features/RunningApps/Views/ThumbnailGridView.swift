import SwiftUI

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    @State private var appearedThumbnails: Set<CGWindowID> = []
    
    private var orderedThumbnails: [WindowThumbnail] {
        sideBarService.position == .right ? Array(thumbnails.reversed()) : thumbnails
    }
    
    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(Array(orderedThumbnails.enumerated()), id: \.element.id) { index, thumbnail in
                            ThumbnailButton(
                                thumbnail: thumbnail,
                                onThumbnailClick: onThumbnailClick,
                                onCloseWindow: onCloseWindow,
                                onTileWindow: onTileWindow,
                                hoveredWindowTitle: $hoveredWindowTitle,
                                hoveredThumbnail: $hoveredThumbnail
                            )
                            .id(thumbnail.id)
                            // Staggered entrance animation
                            .opacity(appearedThumbnails.contains(thumbnail.id) ? 1 : 0)
                            .scaleEffect(appearedThumbnails.contains(thumbnail.id) ? 1 : 0.8)
                            .offset(y: appearedThumbnails.contains(thumbnail.id) ? 0 : 15)
                            .onAppear {
                                // Stagger the animation based on index
                                let delay = Double(index) * 0.05
                                withAnimation(AnimationConfig.bouncySpring.delay(delay)) {
                                    appearedThumbnails.insert(thumbnail.id)
                                }
                            }
                            .onDisappear {
                                // Clean up when thumbnail disappears
                                appearedThumbnails.remove(thumbnail.id)
                            }
                            .transition(.asymmetric(
                                insertion: .opacity
                                    .combined(with: .scale(scale: 0.8))
                                    .combined(with: .offset(y: 15)),
                                removal: .opacity
                                    .combined(with: .scale(scale: 0.9))
                            ))
                        }
                    }
                    .animation(AnimationConfig.smoothSpring, value: thumbnails.map { $0.id })
                    .padding(.top, 16)
                    .padding(.bottom, 4)
                    .padding(.horizontal, 16)
                    .frame(minWidth: geometry.size.width, alignment: sideBarService.position == .right ? .trailing : .leading)
                }
                .onChange(of: thumbnails.map { "\($0.id)-\($0.windowFrame.origin.x)-\($0.windowFrame.origin.y)-\($0.windowFrame.width)-\($0.windowFrame.height)" }) { _, _ in
                    // Scroll to show the first (most recent) thumbnail after updates
                    if let firstThumbnail = thumbnails.first {
                        withAnimation(AnimationConfig.smoothSpring) {
                            proxy.scrollTo(firstThumbnail.id, anchor: sideBarService.position == .right ? .trailing : .leading)
                        }
                    }
                }
            }
        }
        .frame(height: 100)
    }
}

// MARK: - Empty State View
struct EmptyThumbnailsView: View {
    @State private var isAnimating = false
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "rectangle.on.rectangle.slash")
                .font(.system(size: 24))
                .foregroundStyle(.secondary)
                .scaleEffect(isAnimating ? 1.05 : 1.0)
                .animation(.easeInOut(duration: 2).repeatForever(autoreverses: true), value: isAnimating)
            
            Text("No windows")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(height: 92)
        .onAppear {
            isAnimating = true
        }
    }
}
