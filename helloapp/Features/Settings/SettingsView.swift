import SwiftUI

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    
    var body: some View {
        Form {
            Section {
                Picker("Sidebar background", selection: $settings.sidebarOpacity) {
                    ForEach(SidebarOpacity.allCases, id: \.self) { opacity in
                        Text(opacity.displayName).tag(opacity)
                    }
                }
            } header: {
                Text("Appearance")
            }

            Section {
                Toggle("Sort by last accessed time", isOn: $settings.sortByLastAccessed)
            } header: {
                Text("Sorting")
            } footer: {
                Text("When enabled, apps and windows are sorted by most recently accessed. When disabled, they maintain their original order.")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 300)
    }
}

#Preview {
    SettingsView()
}

