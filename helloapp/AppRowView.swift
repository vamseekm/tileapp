import SwiftUI

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    @Binding var hoveredWindowTitle: String?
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
                        ThumbnailGridView(thumbnails: thumbnails, onThumbnailClick: onThumbnailClick, hoveredWindowTitle: $localHoveredTitle)
                            .transition(.opacity)
                    } else {
                        Text("No windows")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(height: 80)
                            .transition(.opacity)
                    }
                }
                
                if isHovered {
                    Text(localHoveredTitle ?? " ")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(localHoveredTitle != nil ? Color.black.opacity(0.7) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .transition(.opacity.animation(.easeInOut(duration: 0.15)))
                }
            }
        }
        .padding(isHovered ? 10 : 4)
        .background {
            RoundedRectangle(cornerRadius: 8)
                .fill(isHovered ? Color.white.opacity(0.25) : Color.clear)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isHovered ? Color.white.opacity(0.5) : Color.clear, lineWidth: 1)
        }
        .scaleEffect(isHovered ? 1.02 : 1.0, anchor: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, isHovered ? 6 : 12)
        .onHover { hovering in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isHovered = hovering
            }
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
    
    var body: some View {
        HStack(spacing: 6) {
            ForEach(thumbnails) { thumbnail in
                ThumbnailButton(thumbnail: thumbnail, onThumbnailClick: onThumbnailClick, hoveredWindowTitle: $hoveredWindowTitle)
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
    @State private var isPressed = false
    @State private var isHovered = false
    
    var body: some View {
        Button(action: {
            onThumbnailClick(thumbnail.id)
        }) {
            Image(nsImage: thumbnail.image)
                .resizable()
                .aspectRatio(contentMode: .fit)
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
                    }
                }
                .scaleEffect(isPressed ? 0.95 : 1.0)
                .animation(.easeInOut(duration: 0.1), value: isPressed)
                .animation(.easeInOut(duration: 0.2), value: isHovered)
        }
        .buttonStyle(ScaleButtonStyle(isPressed: $isPressed))
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                hoveredWindowTitle = thumbnail.windowTitle
            } else if hoveredWindowTitle == thumbnail.windowTitle {
                hoveredWindowTitle = nil
            }
        }
    }
}

