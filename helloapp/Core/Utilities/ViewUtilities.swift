import SwiftUI
import AppKit

struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    
    func makeNSView(context: Context) -> NSVisualEffectView {
        let visualEffectView = NSVisualEffectView()
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
        visualEffectView.state = .active
        return visualEffectView
    }
    
    func updateNSView(_ visualEffectView: NSVisualEffectView, context: Context) {
        visualEffectView.material = material
        visualEffectView.blendingMode = blendingMode
    }
}

struct ScaleButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { isPressed = $1 }
    }
}

// MARK: - Animated Quit Button
struct QuitButton: View {
    let action: () -> Void
    
    @State private var isHovered = false
    @State private var isPressed = false
    @State private var rotation: Double = 0
    
    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                isPressed = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPressed = false
                action()
            }
        }) {
            ZStack {
                // Background glow
                Circle()
                    .fill(Color.red.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .blur(radius: isHovered ? 8 : 0)
                    .opacity(isHovered ? 1 : 0)
                
                // Main button
                Circle()
                    .fill(
                        LinearGradient(
                            colors: isHovered 
                                ? [Color.red, Color.red.opacity(0.8)]
                                : [Color(NSColor.controlBackgroundColor).opacity(0.9), Color(NSColor.controlBackgroundColor).opacity(0.7)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 36, height: 36)
                    .overlay(
                        Circle()
                            .stroke(
                                isHovered 
                                    ? Color.red.opacity(0.5)
                                    : Color.gray.opacity(0.2),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: isHovered ? Color.red.opacity(0.3) : .black.opacity(0.1), radius: isHovered ? 6 : 2, y: 1)
                
                // Power icon
                Image(systemName: "power")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isHovered ? .white : .red)
                    .rotationEffect(.degrees(rotation))
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.85 : (isHovered ? 1.1 : 1.0))
        .animation(AnimationConfig.bouncySpring, value: isHovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.5), value: isPressed)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                withAnimation(.easeInOut(duration: 0.3)) {
                    rotation = 180
                }
            } else {
                withAnimation(.easeInOut(duration: 0.3)) {
                    rotation = 0
                }
            }
        }
        .padding(.bottom, 4)
    }
}

struct TransparentBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct WindowAccessor: NSViewRepresentable {
    let callback: (NSWindow?) -> Void
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            self.callback(view.window)
        }
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct WindowConfigurator {
    static func configureWindowForApp(_ window: NSWindow?) {
        guard let window = window else { return }
        
        // Set activation policy to accessory to prevent focus stealing
        NSApp.setActivationPolicy(.accessory)
        
        // Make window transparent and borderless
        window.styleMask = [.borderless, .fullSizeContentView, .nonactivatingPanel]
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        
        // Keep window always on top
        window.level = .floating
        
        // Position window: left horizontally, center vertically
        if let screen = NSScreen.main {
            let screenFrame = screen.visibleFrame
            let windowHeight = window.frame.height
            
            // Left aligned horizontally (hidden initially)
            let x = screen.frame.minX - window.frame.width
            // Center aligned vertically
            let y = screenFrame.midY - (windowHeight / 2)
            
            window.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }
    
    static func configureWindowForPermissions(_ window: NSWindow?) {
        guard let window = window else { return }
        
        // Set activation policy to regular so user can interact with permissions dialog normally
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        // Restore standard window appearance
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isOpaque = true
        window.backgroundColor = NSColor.windowBackgroundColor
        window.hasShadow = true
        window.titlebarAppearsTransparent = false
        window.titleVisibility = .visible
        window.title = "Permissions Required"
        
        // Reset level
        window.level = .normal
        
        // Center the window
        window.center()
        
        // Set a reasonable size for the permission window
        window.setContentSize(NSSize(width: 500, height: 400))
    }
}

// MARK: - Animated Icon Button
struct IconButton: View {
    let systemName: String
    let action: () -> Void
    var color: Color = .primary
    var hoverColor: Color = .blue
    var size: CGFloat = 16
    
    @State private var isHovered = false
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.6)) {
                isPressed = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPressed = false
                action()
            }
        }) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(isHovered ? hoverColor : color)
                .frame(width: size + 16, height: size + 16)
                .background(
                    Circle()
                        .fill(isHovered ? hoverColor.opacity(0.15) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.85 : (isHovered ? 1.1 : 1.0))
        .animation(AnimationConfig.quickSpring, value: isHovered)
        .animation(.spring(response: 0.15, dampingFraction: 0.6), value: isPressed)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Pill Button Style
struct PillButtonStyle: ButtonStyle {
    var isDestructive: Bool = false
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(
                        isDestructive
                            ? (configuration.isPressed ? Color.red.opacity(0.8) : Color.red)
                            : (configuration.isPressed ? Color.blue.opacity(0.8) : Color.blue)
                    )
            )
            .foregroundStyle(.white)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Soft Button Style
struct SoftButtonStyle: ButtonStyle {
    var color: Color = .blue
    
    @State private var isHovered = false
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(configuration.isPressed ? 0.2 : (isHovered ? 0.15 : 0.1)))
            )
            .foregroundStyle(color)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}
