import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Text("General") }
            AppearanceSettingsTab()
                .tabItem { Text("Appearance") }
            BehaviorSettingsTab()
                .tabItem { Text("Behavior") }
        }
        .frame(width: 400, height: 180)
    }
}

struct GeneralSettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: $settings.launchAtLogin)
        }
        .formStyle(.grouped)
    }
}

struct AppearanceSettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Picker("Sidebar background", selection: $settings.sidebarOpacity) {
                ForEach(SidebarOpacity.allCases, id: \.self) { opacity in
                    Text(opacity.displayName).tag(opacity)
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct BehaviorSettingsTab: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Toggle("Sort by last accessed time", isOn: $settings.sortByLastAccessed)
        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .bottom) {
            Text("When enabled, apps and windows are sorted by most recently accessed.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding()
        }
    }
}

#Preview {
    SettingsView()
}
