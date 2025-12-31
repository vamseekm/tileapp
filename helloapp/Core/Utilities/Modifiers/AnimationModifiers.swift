//
//  AnimationModifiers.swift
//  helloapp
//
//  Animation configuration and entrance animation modifiers.
//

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
    func bounceIn(delay: Double = 0) -> some View {
        modifier(BounceInModifier(delay: delay))
    }

    func slideIn(from edge: Edge, delay: Double = 0) -> some View {
        modifier(SlideInModifier(edge: edge, delay: delay))
    }
}
