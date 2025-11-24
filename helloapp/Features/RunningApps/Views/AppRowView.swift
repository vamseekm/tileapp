import SwiftUI
import AppKit

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    var onDragStarted: (() -> Void)? = nil
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    @State private var localHoveredTitle: String?
    @State private var isHovered: Bool = false
    @State private var hasAppeared: Bool = false
    
    private enum RowState {
        case loading
        case content([WindowThumbnail])
        case empty
    }
    
    private var currentState: RowState {
        if isLoading {
            return .loading
        }
        if let thumbnails = thumbnails, !thumbnails.isEmpty {
            return .content(thumbnails)
        }
        return .empty
    }
    
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if sideBarService.position == .left {
                // Standard Layout: Icon Left, Content Right
                iconView
                contentView
            } else {
                // Right Layout: Content Left, Icon Right
                contentView
                iconView
            }
        }
        .frame(maxWidth: .infinity, alignment: sideBarService.position == .right ? .trailing : .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(isHovered ? 0.08 : 0))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(isHovered ? 0.12 : 0), lineWidth: 1)
                )
        )
        .scaleEffect(hasAppeared ? 1.0 : 0.95)
        .opacity(hasAppeared ? 1.0 : 0)
        .offset(x: hasAppeared ? 0 : (sideBarService.position == .left ? -20 : 20))
        .animation(AnimationConfig.smoothSpring, value: isHovered)
        .onAppear {
            withAnimation(AnimationConfig.smoothSpring.delay(0.1)) {
                hasAppeared = true
            }
        }
        .onHover { hovering in
            withAnimation(AnimationConfig.smoothSpring) {
                isHovered = hovering
            }
        }
    }
    
    private var iconView: some View {
        AppIconView(icon: app.icon, app: app, onDragStarted: onDragStarted)
            .padding(sideBarService.position == .left ? .leading : .trailing, 0)
    }
    
    private var contentView: some View {
        VStack(alignment: sideBarService.position == .right ? .trailing : .leading, spacing: 8) {
            Group {
                switch currentState {
                case .loading:
                    HStack(spacing: 12) {
                        LoadingDotsView(dotCount: 3, dotSize: 5, color: .white.opacity(0.6))
                        Text("Loading...")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 100, height: 60)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.9)),
                        removal: .opacity
                    ))
                    
                case .content(let thumbs):
                    ThumbnailGridView(
                        thumbnails: thumbs,
                        onThumbnailClick: onThumbnailClick,
                        onCloseWindow: onCloseWindow,
                        onTileWindow: onTileWindow,
                        hoveredWindowTitle: $localHoveredTitle,
                        hoveredThumbnail: $hoveredThumbnail
                    )
                    .id(thumbs.map { $0.id })
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 0.95)).combined(with: .offset(y: 10)),
                        removal: .opacity.combined(with: .scale(scale: 0.95))
                    ))
                    
                case .empty:
                    Text("No windows")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(height: 92)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
            .animation(AnimationConfig.smoothSpring, value: thumbnails?.map { $0.windowFrame } ?? [])
        }
    }
}

#Preview {
    AppRowView(
        app: RunningApp(id: "com.test", name: "Test App", bundleIdentifier: "com.test", icon: nil, processIdentifier: 123),
        isLoading: false,
        thumbnails: [
            WindowThumbnail(
                id: 1,
                image: NSImage(systemSymbolName: "circle", accessibilityDescription: nil)!,
                windowTitle: "Win 1",
                windowFrame: CGRect(x: 0, y: 0, width: 100, height: 100),
                processID: 123,
                isLight: true
            )
        ],
        onThumbnailClick: { _ in },
        onCloseWindow: { _ in },
        onTileWindow: { _, _ in },
        hoveredWindowTitle: .constant(nil),
        hoveredThumbnail: .constant(nil)
    )
    .padding()
}
