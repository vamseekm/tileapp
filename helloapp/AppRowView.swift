import SwiftUI
import AppKit

struct AppRowView: View {
    let app: RunningApp
    let isLoading: Bool
    let thumbnails: [WindowThumbnail]?
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void // Added closure
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @State private var localHoveredTitle: String?
    @State private var isHovered: Bool = false
    
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            AppIconView(icon: app.icon, app: app)
                .padding(.leading, 0)
            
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
                            onCloseWindow: onCloseWindow, // Pass it down
                            hoveredWindowTitle: $localHoveredTitle,
                            hoveredThumbnail: $hoveredThumbnail
                        )
                            .transition(.opacity)
                    } else {
                        Text("No windows")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(height: 92)
                            .transition(.opacity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(isHovered ? 0.05 : 0))
                .animation(.easeInOut(duration: 0.2), value: isHovered)
        )
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

struct AppIconView: View {
    let icon: NSImage?
    let app: RunningApp? // Added app to access processIdentifier
    @State private var isHovered = false
    
    var body: some View {
        Group {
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
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
        .onHover { hovering in
            isHovered = hovering
        }
        .contextMenu {
            if let app = app,
               let runningApp = NSRunningApplication(processIdentifier: app.processIdentifier) {
                
                Button {
                    runningApp.activate(options: .activateAllWindows)
                } label: {
                    Label("Open", systemImage: "arrow.up.forward.app")
                }
                
                Button {
                    if runningApp.isHidden {
                        runningApp.unhide()
                    } else {
                        runningApp.hide()
                    }
                } label: {
                    if runningApp.isHidden {
                        Label("Unhide", systemImage: "eye")
                    } else {
                        Label("Hide", systemImage: "eye.slash")
                    }
                }
                
                Divider()
                
                Button(role: .destructive) {
                    runningApp.terminate()
                } label: {
                    Label("Quit", systemImage: "xmark.circle")
                }
            }
        }
    }
}

struct ThumbnailGridView: View {
    let thumbnails: [WindowThumbnail]
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void // Added closure
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(thumbnails) { thumbnail in
                    ThumbnailButton(
                        thumbnail: thumbnail,
                        onThumbnailClick: onThumbnailClick,
                        onCloseWindow: onCloseWindow, // Pass it down
                        hoveredWindowTitle: $hoveredWindowTitle,
                        hoveredThumbnail: $hoveredThumbnail
                    )
                        .transition(.opacity.combined(with: .scale))
                }
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
        }
        .frame(height: 92)
    }
}

struct ThumbnailButton: View {
    let thumbnail: WindowThumbnail
    let onThumbnailClick: (CGWindowID) -> Void
    let onCloseWindow: (CGWindowID) -> Void // Added closure
    @Binding var hoveredWindowTitle: String?
    @Binding var hoveredThumbnail: WindowThumbnail?
    @State private var isPressed = false
    @State private var isHovered = false
    @State private var isCloseHovered = false // State for close button hover
    
    private var screenFrame: CGRect {
        NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1920, height: 1080)
    }
    
    var body: some View {
        Button(action: {
            onThumbnailClick(thumbnail.id)
        }) {
            // Container representing the screen
            ZStack(alignment: .topLeading) {
                // Screen Background
                RoundedRectangle(cornerRadius: 4)
                    .fill(thumbnail.isLight ? Color.black.opacity(0.6) : Color.white.opacity(0.2))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(thumbnail.isLight ? Color.white.opacity(0.2) : Color.black.opacity(0.2), lineWidth: 1)
                    )
                
                // Window Preview positioned relatively
                GeometryReader { geo in
                    let scale = geo.size.width / screenFrame.width
                    
                    LiveWindowPreview(
                        windowID: thumbnail.id,
                        initialImage: thumbnail.image,
                        isHovered: isHovered
                    )
                    .frame(
                        width: thumbnail.windowFrame.width * scale,
                        height: thumbnail.windowFrame.height * scale
                    )
                    .position(
                        x: (thumbnail.windowFrame.minX * scale) + (thumbnail.windowFrame.width * scale / 2),
                        y: (thumbnail.windowFrame.minY * scale) + (thumbnail.windowFrame.height * scale / 2)
                    )
                }
            }
            .aspectRatio(screenFrame.size, contentMode: .fit)
            .frame(height: 80) // Fixed height for the thumbnail container
            .background(Color.black.opacity(0.1))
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
                        .opacity(0) 
                }
            }
            // Close Button Overlay
            .overlay(alignment: .topLeading) {
                if isHovered {
                    Button(action: {
                        onCloseWindow(thumbnail.id)
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 16, height: 16)
                            .background(Color.red.opacity(0.8))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(2)
                    .onHover { hovering in
                        isCloseHovered = hovering
                    }
                    .scaleEffect(isCloseHovered ? 1.1 : 1.0)
                    .transition(.scale.animation(.spring(response: 0.3, dampingFraction: 0.7)))
                }
            }
            .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
            .animation(.easeInOut(duration: 0.1), value: isPressed)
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

