//
//  ButtonComponents.swift
//  helloapp
//
//  Reusable button components with animations.
//

import SwiftUI
import AppKit

// MARK: - Animated Quit Button

struct QuitButton: View {
    let action: () -> Void

    @State private var isHovered = false
    @State private var isPressed = false
    @State private var rotation: Double = 0

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                isPressed = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPressed = false
                action()
            }
        }) {
            ZStack {
                // Background glow
                Circle()
                    .fill(Color.red.opacity(0.2))
                    .frame(width: 44, height: 44)
                    .blur(radius: isHovered ? 8 : 0)
                    .opacity(isHovered ? 1 : 0)

                // Main button
                Circle()
                    .fill(
                        LinearGradient(
                            colors: isHovered
                                ? [Color.red, Color.red.opacity(0.8)]
                                : [Color(NSColor.controlBackgroundColor).opacity(0.9), Color(NSColor.controlBackgroundColor).opacity(0.7)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 36, height: 36)
                    .overlay(
                        Circle()
                            .stroke(
                                isHovered
                                    ? Color.red.opacity(0.5)
                                    : Color.gray.opacity(0.2),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: isHovered ? Color.red.opacity(0.3) : .black.opacity(0.1), radius: isHovered ? 6 : 2, y: 1)

                // Power icon
                Image(systemName: "power")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(isHovered ? .white : .red)
                    .rotationEffect(.degrees(rotation))
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.9 : (isHovered ? 1.05 : 1.0))
        .animation(AnimationConfig.bouncySpring, value: isHovered)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPressed)
        .onHover { hovering in
            isHovered = hovering
            if hovering {
                withAnimation(.easeInOut(duration: 0.3)) {
                    rotation = 180
                }
            } else {
                withAnimation(.easeInOut(duration: 0.3)) {
                    rotation = 0
                }
            }
        }
        .padding(.bottom, 4)
    }
}

// MARK: - Animated Icon Button

struct IconButton: View {
    let systemName: String
    let action: () -> Void
    var color: Color = .primary
    var hoverColor: Color = .accentColor
    var size: CGFloat = 16

    @State private var isHovered = false
    @State private var isPressed = false

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.15, dampingFraction: 0.6)) {
                isPressed = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                isPressed = false
                action()
            }
        }) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(isHovered ? hoverColor : color)
                .frame(width: size + 16, height: size + 16)
                .background(
                    Circle()
                        .fill(isHovered ? hoverColor.opacity(0.15) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .scaleEffect(isPressed ? 0.9 : (isHovered ? 1.05 : 1.0))
        .animation(AnimationConfig.quickSpring, value: isHovered)
        .animation(.spring(response: 0.15, dampingFraction: 0.7), value: isPressed)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
