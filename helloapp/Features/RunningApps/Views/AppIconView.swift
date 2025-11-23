import SwiftUI

struct AppIconView: View {
    let icon: NSImage?
    let app: RunningApp?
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
        .hoverEffect(isHovered: isHovered)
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

#Preview {
    AppIconView(icon: nil, app: nil)
        .padding()
}
