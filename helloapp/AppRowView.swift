import SwiftUI

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @State private var localHoveredTitle: String?
    @State private var isHovered: Bool = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            AppIconView(icon: app.icon)
                .padding(.leading, 0)
                .padding(.top, 16)
            
            VStack(alignment: .leading, spacing: 8) {
                Group {
                    if isLoading {
                        ProgressView()
                        .frame(width: 100, height: 60)
                        .transition(.opacity)
                    } else if let thumbnails = thumbnails, !thumbnails.isEmpty {
                        ThumbnailGridView(
                            thumbnails: thumbnails,
                            onThumbnailClick: onThumbnailClick,
                            hoveredWindowTitle: $localHoveredTitle,
                            hoveredThumbnail: $hoveredThumbnail
                        )
                            .transition(.opacity)
                    } else {
                        Text("No windows")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(height: 80)
                            .transition(.opacity)
                    }
                }
            }
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

struct AppIconView: View {
    let icon: NSImage?
    
    var body: some View {
        if let icon = icon {
            Image(nsImage: icon)
            
                .resizable()
                .frame(width: 48, height: 48)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Image(systemName: "app.fill")
                .frame(width: 48, height: 48)
                .foregroundStyle(.gray)
        }
    }
}

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(thumbnails) { thumbnail in
                ThumbnailButton(
                    thumbnail: thumbnail,
                    onThumbnailClick: onThumbnailClick,
                    hoveredWindowTitle: $hoveredWindowTitle,
                    hoveredThumbnail: $hoveredThumbnail
                )
                    .transition(.opacity.combined(with: .scale))
            }
        }
        .frame(height: 80)
    }
}

struct ThumbnailButton: View {
    let thumbnail: WindowThumbnail
    let onThumbnailClick: (CGWindowID) -> Void
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @State private var isPressed = false
    @State private var isHovered = false
    
    var body: some View {
        Button(action: {
            onThumbnailClick(thumbnail.id)
        }) {
            LiveWindowPreview(
                windowID: thumbnail.id,
                initialImage: thumbnail.image,
                isHovered: isHovered
            )
            .frame(height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay {
                ZStack(alignment: .bottomLeading) {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isHovered ? Color.white.opacity(0.9) : Color.white.opacity(0.6), lineWidth: 1)
                        .shadow(color: isHovered ? Color.white.opacity(0.5) : Color.clear, radius: isHovered ? 4 : 0)
                    
                    Text(thumbnail.windowTitle)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(4)
                        .background(Color.black.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .padding(4)
                        .opacity(0) // Hide title but keep layout if needed, or remove entirely if overlay is not needed
                }
            }
            .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.1 : 1.0))
            .animation(.easeInOut(duration: 0.1), value: isPressed)
            .animation(.easeInOut(duration: 0.2), value: isHovered)
        }
        .buttonStyle(ScaleButtonStyle(isPressed: $isPressed))
        .zIndex(isHovered ? 1 : 0)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                hoveredWindowTitle = thumbnail.windowTitle
                hoveredThumbnail = thumbnail
            } else {
                if hoveredWindowTitle == thumbnail.windowTitle {
                hoveredWindowTitle = nil
                }
                if hoveredThumbnail == thumbnail {
                    hoveredThumbnail = nil
                }
            }
        }
    }
}

