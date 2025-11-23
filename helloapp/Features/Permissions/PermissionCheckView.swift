import SwiftUI
import Combine

struct PermissionCheckView: View {
    @StateObject private var permissionsService = PermissionsService.shared
    
    // Timer to periodically check permissions while the window is open
    let timer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 30) {
            Text("Permissions Required")
                .font(.title)
                .fontWeight(.bold)
            
            Text("HelloApp needs these permissions to function correctly.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            
            VStack(spacing: 20) {
                PermissionRow(
                    title: "Screen Recording",
                    description: "Required to capture window thumbnails.",
                    isGranted: permissionsService.hasScreenRecordingPermission,
                    action: {
                        permissionsService.requestScreenRecordingPermission()
                    }
                )
                
                PermissionRow(
                    title: "Accessibility",
                    description: "Required to focus windows.",
                    isGranted: permissionsService.hasAccessibilityPermission,
                    action: {
                        permissionsService.requestAccessibilityPermission()
                    }
                )
            }
            .padding()
            
            if permissionsService.allPermissionsGranted {
                Text("All permissions granted!")
                    .foregroundStyle(.green)
                    .fontWeight(.medium)
            } else {
                Text("Please grant permissions to continue.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Button("Check Again") {
                permissionsService.checkPermissions()
            }
            .buttonStyle(.bordered)
        }
        .padding(40)
        .frame(width: 500)
        .onReceive(timer) { _ in
            permissionsService.checkPermissions()
        }
    }
}

struct PermissionRow: View {
    let title: String
    let description: String
    let isGranted: Bool
    let action: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            if isGranted {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.title2)
            } else {
                Button("Grant") {
                    action()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        }
    }
}

#Preview {
    PermissionCheckView()
}

