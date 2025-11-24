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
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(isHovered ? 0.3 : 0), lineWidth: 1.5)
                    )
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: 32))
                    .frame(width: 48, height: 48)
                    .foregroundStyle(.gray)
            }
        }
        .scaleEffect(isPressed ? 0.9 : (isHovered ? 1.1 : 1.0))
        .shadow(color: isHovered ? Color.white.opacity(0.2) : .clear, radius: isHovered ? 8 : 0)
        .brightness(isHovered ? 0.05 : 0)
        .rotation3DEffect(
            .degrees(isHovered ? 5 : 0),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.5
        )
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
