import SwiftUI

struct AppIconView: View {
    let icon: NSImage?
    let app: RunningApp?
    var onDragStarted: (() -> Void)? = nil
    @State private var isHovered = false
    @State private var isPressed = false
    @State private var showContextMenu = false
    
    var body: some View {
        Group {
            if let icon = icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(isHovered ? 0.2 : 0), lineWidth: 1)
                    )
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 32))
                    .frame(width: 48, height: 48)
                    .foregroundStyle(.gray)
            }
        }
        .scaleEffect(isPressed ? 0.95 : (isHovered ? 1.05 : 1.0))
        .shadow(color: isHovered ? Color.white.opacity(0.15) : .clear, radius: isHovered ? 6 : 0)
        .brightness(isHovered ? 0.03 : 0)
        .animation(AnimationConfig.bouncySpring, value: isHovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isPressed)
        .onHover { hovering in
            withAnimation(AnimationConfig.bouncySpring) {
                isHovered = hovering
            }
        }
        .gesture(
            TapGesture()
                .onEnded { _ in
                    // Press feedback on tap
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                            isPressed = false
                        }
                    }
                }
        )
        .onDrag {
            onDragStarted?()
            return NSItemProvider(object: (app?.id ?? "") as NSString)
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

#Preview {
    HStack(spacing: 20) {
        AppIconView(icon: nil, app: nil)
        AppIconView(icon: NSImage(systemSymbolName: "star.fill", accessibilityDescription: nil), app: nil)
    }
    .padding(40)
    .background(Color.black.opacity(0.8))
}
