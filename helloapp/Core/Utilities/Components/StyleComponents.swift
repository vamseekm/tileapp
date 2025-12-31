//
//  StyleComponents.swift
//  helloapp
//
//  Custom button styles.
//

import SwiftUI

// MARK: - Scale Button Style

struct ScaleButtonStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { isPressed = $1 }
    }
}

// MARK: - Pill Button Style

struct PillButtonStyle: ButtonStyle {
    var isDestructive: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(
                        isDestructive
                            ? (configuration.isPressed ? Color.red.opacity(0.8) : Color.red)
                            : (configuration.isPressed ? Color.accentColor.opacity(0.8) : Color.accentColor)
                    )
            )
            .foregroundStyle(.white)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Soft Button Style

struct SoftButtonStyle: ButtonStyle {
    var color: Color = .accentColor

    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(configuration.isPressed ? 0.2 : (isHovered ? 0.15 : 0.1)))
            )
            .foregroundStyle(color)
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}
