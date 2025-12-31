//
//  VisualEffectModifiers.swift
//  helloapp
//
//  Visual effect modifiers for shimmer, glow, pulse, and other effects.
//

import SwiftUI

// MARK: - Shimmer Effect

struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = 0
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive {
                    LinearGradient(
                        colors: [
                            .clear,
                            .white.opacity(0.2),
                            .clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .offset(x: phase)
                    .mask(content)
                    .onAppear {
                        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                            phase = 200
                        }
                    }
                }
            }
    }
}

// MARK: - Pulse Effect

struct PulseModifier: ViewModifier {
    @State private var isPulsing = false
    let isActive: Bool
    let intensity: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(isActive && isPulsing ? 1.0 + intensity : 1.0)
            .opacity(isActive && isPulsing ? 0.85 : 1.0)
            .onAppear {
                guard isActive else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
            .onChange(of: isActive) { _, newValue in
                if newValue {
                    withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                        isPulsing = true
                    }
                } else {
                    isPulsing = false
                }
            }
    }
}

// MARK: - Glow Effect

struct GlowModifier: ViewModifier {
    let isActive: Bool
    let color: Color
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .shadow(color: isActive ? color.opacity(0.6) : .clear, radius: isActive ? radius : 0)
            .shadow(color: isActive ? color.opacity(0.3) : .clear, radius: isActive ? radius * 1.5 : 0)
            .animation(AnimationConfig.smoothSpring, value: isActive)
    }
}

// MARK: - Floating Effect

struct FloatingModifier: ViewModifier {
    @State private var isFloating = false
    let distance: CGFloat
    let duration: Double

    func body(content: Content) -> some View {
        content
            .offset(y: isFloating ? -distance : distance)
            .onAppear {
                withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) {
                    isFloating = true
                }
            }
    }
}

// MARK: - Breathing Effect (for icons)

struct BreathingModifier: ViewModifier {
    @State private var isBreathing = false
    let isActive: Bool
    let minScale: CGFloat
    let maxScale: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(isActive && isBreathing ? maxScale : minScale)
            .onAppear {
                guard isActive else { return }
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                    isBreathing = true
                }
            }
            .onChange(of: isActive) { _, newValue in
                if newValue {
                    withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                        isBreathing = true
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.3)) {
                        isBreathing = false
                    }
                }
            }
    }
}

// MARK: - Morphing Shape

struct MorphingCircle: View {
    @State private var morphProgress: CGFloat = 0
    let size: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let baseRadius = min(canvasSize.width, canvasSize.height) / 2 * 0.8

            var path = Path()
            let points = 60

            for i in 0..<points {
                let angle = (CGFloat(i) / CGFloat(points)) * .pi * 2
                let wobble = sin(angle * 3 + morphProgress * .pi * 2) * 0.1
                let radius = baseRadius * (1 + wobble)

                let x = center.x + cos(angle) * radius
                let y = center.y + sin(angle) * radius

                if i == 0 {
                    path.move(to: CGPoint(x: x, y: y))
                } else {
                    path.addLine(to: CGPoint(x: x, y: y))
                }
            }
            path.closeSubpath()

            context.fill(path, with: .color(color))
        }
        .frame(width: size, height: size)
        .onAppear {
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                morphProgress = 1
            }
        }
    }
}

// MARK: - View Extensions

extension View {
    func shimmer(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }

    func pulse(isActive: Bool = true, intensity: CGFloat = 0.05) -> some View {
        modifier(PulseModifier(isActive: isActive, intensity: intensity))
    }

    func glow(isActive: Bool, color: Color = .blue, radius: CGFloat = 8) -> some View {
        modifier(GlowModifier(isActive: isActive, color: color, radius: radius))
    }

    func floating(distance: CGFloat = 3, duration: Double = 2.0) -> some View {
        modifier(FloatingModifier(distance: distance, duration: duration))
    }

    func breathing(isActive: Bool, minScale: CGFloat = 1.0, maxScale: CGFloat = 1.03) -> some View {
        modifier(BreathingModifier(isActive: isActive, minScale: minScale, maxScale: maxScale))
    }
}
