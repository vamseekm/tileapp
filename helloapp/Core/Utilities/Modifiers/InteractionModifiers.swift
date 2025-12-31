//
//  InteractionModifiers.swift
//  helloapp
//
//  Interaction-related modifiers for hover, press, and shake effects.
//

import SwiftUI

// MARK: - Hover Effect Modifier

struct HoverEffectModifier: ViewModifier {
    let isHovered: Bool
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(isHovered ? scale : 1.0)
            .brightness(isHovered ? 0.05 : 0)
            .animation(AnimationConfig.bouncySpring, value: isHovered)
    }
}

// MARK: - Row Background Modifier

struct RowBackgroundModifier: ViewModifier {
    let isHovered: Bool

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(isHovered ? 0.08 : 0))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(isHovered ? 0.1 : 0), lineWidth: 1)
                    )
            )
            .animation(AnimationConfig.smoothSpring, value: isHovered)
    }
}

// MARK: - Press Effect

struct PressEffectModifier: ViewModifier {
    let isPressed: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed ? 0.92 : 1.0)
            .brightness(isPressed ? -0.05 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isPressed)
    }
}

// MARK: - Shake Effect (for errors/attention)

struct ShakeModifier: ViewModifier {
    @Binding var trigger: Bool

    func body(content: Content) -> some View {
        content
            .offset(x: trigger ? -5 : 0)
            .animation(.interpolatingSpring(stiffness: 500, damping: 5), value: trigger)
            .onChange(of: trigger) { _, newValue in
                if newValue {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        trigger = false
                    }
                }
            }
    }
}

// MARK: - Animated Checkmark

struct AnimatedCheckmark: View {
    let isChecked: Bool
    let size: CGFloat
    let color: Color

    @State private var trimEnd: CGFloat = 0

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.15))
                .frame(width: size, height: size)
                .scaleEffect(isChecked ? 1.0 : 0.5)
                .opacity(isChecked ? 1.0 : 0)

            Image(systemName: "checkmark")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundStyle(color)
                .scaleEffect(isChecked ? 1.0 : 0)
                .opacity(isChecked ? 1.0 : 0)
        }
        .animation(AnimationConfig.bouncySpring, value: isChecked)
    }
}

// MARK: - Loading Dots Animation

struct LoadingDotsView: View {
    @State private var activeIndex = 0
    let dotCount: Int
    let dotSize: CGFloat
    let color: Color

    init(dotCount: Int = 3, dotSize: CGFloat = 6, color: Color = .white) {
        self.dotCount = dotCount
        self.dotSize = dotSize
        self.color = color
    }

    var body: some View {
        HStack(spacing: dotSize) {
            ForEach(0..<dotCount, id: \.self) { index in
                Circle()
                    .fill(color)
                    .frame(width: dotSize, height: dotSize)
                    .scaleEffect(activeIndex == index ? 1.2 : 0.8)
                    .opacity(activeIndex == index ? 1.0 : 0.4)
            }
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { _ in
                withAnimation(.easeInOut(duration: 0.2)) {
                    activeIndex = (activeIndex + 1) % dotCount
                }
            }
        }
    }
}

// MARK: - View Extensions

extension View {
    func hoverEffect(isHovered: Bool, scale: CGFloat = 1.05) -> some View {
        modifier(HoverEffectModifier(isHovered: isHovered, scale: scale))
    }

    func rowBackground(isHovered: Bool) -> some View {
        modifier(RowBackgroundModifier(isHovered: isHovered))
    }

    func pressEffect(isPressed: Bool) -> some View {
        modifier(PressEffectModifier(isPressed: isPressed))
    }

    func shake(trigger: Binding<Bool>) -> some View {
        modifier(ShakeModifier(trigger: trigger))
    }
}
