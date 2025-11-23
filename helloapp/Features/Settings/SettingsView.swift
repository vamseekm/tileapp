import SwiftUI

struct SettingsView: View {
    var body: some View {
        VStack {
            Text("Settings")
                .font(.title)
                .padding()
            Text("Blank Settings Window")
                .foregroundStyle(.secondary)
        }
        .frame(width: 400, height: 300)
    }
}

#Preview {
    SettingsView()
}

