import SwiftUI

struct TileOptionButton: View {
    let iconName: String
    let action: () -> Void
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            Image(systemName: iconName)
                .font(.system(size: 10))
                .foregroundStyle(isHovered ? .white : .secondary)
                .frame(width: 20, height: 20)
                .background(isHovered ? Color.blue.opacity(0.8) : Color.white.opacity(0.2))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

#Preview {
    HStack {
        TileOptionButton(iconName: "rectangle.inset.filled", action: {})
        TileOptionButton(iconName: "rectangle.inset.filled", action: {})
    }
    .padding()
    .background(Color.gray)
}

