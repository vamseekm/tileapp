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

struct QuitButton: View {
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Image(systemName: "power")
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor).opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .foregroundStyle(.red)
        }
        .buttonStyle(.plain)
        .frame(width: 48)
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

