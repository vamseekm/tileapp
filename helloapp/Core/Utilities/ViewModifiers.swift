import SwiftUI

struct HoverEffectModifier: ViewModifier {
    let isHovered: Bool
    let scale: CGFloat
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered ? scale : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isHovered)
    }
}

struct RowBackgroundModifier: ViewModifier {
    let isHovered: Bool
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(isHovered ? 0.05 : 0))
                    .animation(.easeInOut(duration: 0.2), value: isHovered)
            )
    }
}

extension View {
    func hoverEffect(isHovered: Bool, scale: CGFloat = 1.05) -> some View {
        modifier(HoverEffectModifier(isHovered: isHovered, scale: scale))
    }
    
    func rowBackground(isHovered: Bool) -> some View {
        modifier(RowBackgroundModifier(isHovered: isHovered))
    }
}

