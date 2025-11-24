import SwiftUI
import AppKit

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void
    let onTileWindow: (CGWindowID, WindowTilingPosition) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @EnvironmentObject var sideBarService: SideBarService
    
    @State private var localHoveredTitle: String?
    @State private var isHovered: Bool = false
    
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
        .rowBackground(isHovered: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
    }
    
    private var iconView: some View {
        AppIconView(icon: app.icon, app: app)
            .padding(sideBarService.position == .left ? .leading : .trailing, 0)
    }
    
    private var contentView: some View {
        VStack(alignment: sideBarService.position == .right ? .trailing : .leading, spacing: 8) {
            Group {
                switch currentState {
                case .loading:
                    ProgressView()
                        .frame(width: 100, height: 60)
                        .transition(.opacity)
                        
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
                    .transition(.opacity)
                    
                case .empty:
                    Text("No windows")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(height: 92)
                        .transition(.opacity)
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: thumbnails?.map { $0.windowFrame } ?? [])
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
