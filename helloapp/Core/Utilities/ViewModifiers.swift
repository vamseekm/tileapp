import SwiftUI

// MARK: - Animation Constants
enum AnimationConfig {
    static let springResponse: CGFloat = 0.35
    static let springDamping: CGFloat = 0.65
    static let quickSpring = Animation.spring(response: 0.25, dampingFraction: 0.7)
    static let smoothSpring = Animation.spring(response: 0.4, dampingFraction: 0.75)
    static let bouncySpring = Animation.spring(response: 0.35, dampingFraction: 0.6)
    static let gentleSpring = Animation.spring(response: 0.5, dampingFraction: 0.8)
}

// MARK: - Hover Effect Modifier (Enhanced)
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

// MARK: - Row Background Modifier (Enhanced)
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

// MARK: - Bounce In Effect
struct BounceInModifier: ViewModifier {
    @State private var hasAppeared = false
    let delay: Double
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(hasAppeared ? 1.0 : 0.5)
            .opacity(hasAppeared ? 1.0 : 0)
            .onAppear {
                withAnimation(AnimationConfig.bouncySpring.delay(delay)) {
                    hasAppeared = true
                }
            }
    }
}

// MARK: - Slide In Effect
struct SlideInModifier: ViewModifier {
    @State private var hasAppeared = false
    let edge: Edge
    let delay: Double
    
    private var offset: CGSize {
        switch edge {
        case .leading: return CGSize(width: -30, height: 0)
        case .trailing: return CGSize(width: 30, height: 0)
        case .top: return CGSize(width: 0, height: -30)
        case .bottom: return CGSize(width: 0, height: 30)
        }
    }
    
    func body(content: Content) -> some View {
        content
            .offset(hasAppeared ? .zero : offset)
            .opacity(hasAppeared ? 1.0 : 0)
            .onAppear {
                withAnimation(AnimationConfig.smoothSpring.delay(delay)) {
                    hasAppeared = true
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

// MARK: - Staggered Animation Container
struct StaggeredAnimationContainer<Content: View>: View {
    let items: Int
    let baseDelay: Double
    let staggerInterval: Double
    let content: (Int, Double) -> Content
    
    init(
        items: Int,
        baseDelay: Double = 0,
        staggerInterval: Double = 0.05,
        @ViewBuilder content: @escaping (Int, Double) -> Content
    ) {
        self.items = items
        self.baseDelay = baseDelay
        self.staggerInterval = staggerInterval
        self.content = content
    }
    
    var body: some View {
        ForEach(0..<items, id: \.self) { index in
            content(index, baseDelay + Double(index) * staggerInterval)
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
    
    func shimmer(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
    
    func pulse(isActive: Bool = true, intensity: CGFloat = 0.05) -> some View {
        modifier(PulseModifier(isActive: isActive, intensity: intensity))
    }
    
    func bounceIn(delay: Double = 0) -> some View {
        modifier(BounceInModifier(delay: delay))
    }
    
    func slideIn(from edge: Edge, delay: Double = 0) -> some View {
        modifier(SlideInModifier(edge: edge, delay: delay))
    }
    
    func glow(isActive: Bool, color: Color = .blue, radius: CGFloat = 8) -> some View {
        modifier(GlowModifier(isActive: isActive, color: color, radius: radius))
    }
    
    func pressEffect(isPressed: Bool) -> some View {
        modifier(PressEffectModifier(isPressed: isPressed))
    }
    
    func floating(distance: CGFloat = 3, duration: Double = 2.0) -> some View {
        modifier(FloatingModifier(distance: distance, duration: duration))
    }
    
    func breathing(isActive: Bool, minScale: CGFloat = 1.0, maxScale: CGFloat = 1.03) -> some View {
        modifier(BreathingModifier(isActive: isActive, minScale: minScale, maxScale: maxScale))
    }
    
    func shake(trigger: Binding<Bool>) -> some View {
        modifier(ShakeModifier(trigger: trigger))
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
