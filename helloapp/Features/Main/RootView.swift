import SwiftUI

struct RootView: View {
    @StateObject private var coordinator = AppCoordinator()
    
    var body: some View {
        Group {
            if coordinator.permissionsGranted {
                RunningAppsScreen()
                    .background { TransparentBackground() }
                    .background {
                        WindowAccessor { window in
                            WindowConfigurator.configureWindowForApp(window)
                        }
                    }
            } else {
                PermissionCheckView()
                    .background {
                        WindowAccessor { window in
                            WindowConfigurator.configureWindowForPermissions(window)
                        }
                    }
            }
        }
        .environmentObject(coordinator)
    }
}

#Preview {
    RootView()
        .environmentObject(SideBarService())
}

