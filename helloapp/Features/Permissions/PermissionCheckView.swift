import SwiftUI
import Combine

struct PermissionCheckView: View {
    @StateObject private var permissionsService = PermissionsService.shared
    @State private var hasAppeared = false
    @State private var showSuccessConfetti = false
    
    // Timer to periodically check permissions while the window is open
    let timer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 30) {
            // Header with animated icon
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.2), Color.purple.opacity(0.1)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 80, height: 80)
                        .scaleEffect(hasAppeared ? 1 : 0.5)
                    
                    Image(systemName: "lock.shield")
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .scaleEffect(hasAppeared ? 1 : 0)
                        .rotationEffect(.degrees(hasAppeared ? 0 : -30))
                }
                .animation(AnimationConfig.bouncySpring.delay(0.1), value: hasAppeared)
                
                Text("Permissions Required")
                    .font(.title)
                    .fontWeight(.bold)
                    .opacity(hasAppeared ? 1 : 0)
                    .offset(y: hasAppeared ? 0 : 20)
                    .animation(AnimationConfig.smoothSpring.delay(0.2), value: hasAppeared)
            }
            
            Text("HelloApp needs these permissions to function correctly.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .opacity(hasAppeared ? 1 : 0)
                .offset(y: hasAppeared ? 0 : 10)
                .animation(AnimationConfig.smoothSpring.delay(0.3), value: hasAppeared)
            
            VStack(spacing: 16) {
                PermissionRow(
                    title: "Screen Recording",
                    description: "Required to capture window thumbnails.",
                    iconName: "rectangle.inset.filled.and.person.filled",
                    isGranted: permissionsService.hasScreenRecordingPermission,
                    action: {
                        permissionsService.requestScreenRecordingPermission()
                    }
                )
                .opacity(hasAppeared ? 1 : 0)
                .offset(x: hasAppeared ? 0 : -30)
                .animation(AnimationConfig.smoothSpring.delay(0.4), value: hasAppeared)
                
                PermissionRow(
                    title: "Accessibility",
                    description: "Required to focus windows.",
                    iconName: "hand.point.up.braille",
                    isGranted: permissionsService.hasAccessibilityPermission,
                    action: {
                        permissionsService.requestAccessibilityPermission()
                    }
                )
                .opacity(hasAppeared ? 1 : 0)
                .offset(x: hasAppeared ? 0 : -30)
                .animation(AnimationConfig.smoothSpring.delay(0.5), value: hasAppeared)
            }
            .padding()
            
            // Status message with animation
            Group {
                if permissionsService.allPermissionsGranted {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .font(.title3)
                        
                        Text("All permissions granted!")
                            .foregroundStyle(.green)
                            .fontWeight(.medium)
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color.green.opacity(0.15))
                            .overlay(
                                Capsule()
                                    .stroke(Color.green.opacity(0.3), lineWidth: 1)
                            )
                    )
                    .transition(.asymmetric(
                        insertion: .scale.combined(with: .opacity),
                        removal: .opacity
                    ))
                } else {
                    Text("Please grant permissions to continue.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .animation(AnimationConfig.bouncySpring, value: permissionsService.allPermissionsGranted)
            
            Button {
                withAnimation(AnimationConfig.bouncySpring) {
                    permissionsService.checkPermissions()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Check Again")
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
            }
            .buttonStyle(AnimatedButtonStyle())
            .opacity(hasAppeared ? 1 : 0)
            .offset(y: hasAppeared ? 0 : 20)
            .animation(AnimationConfig.smoothSpring.delay(0.6), value: hasAppeared)
        }
        .padding(40)
        .frame(width: 500)
        .onAppear {
            withAnimation {
                hasAppeared = true
            }
        }
        .onReceive(timer) { _ in
            permissionsService.checkPermissions()
        }
        .onChange(of: permissionsService.allPermissionsGranted) { _, isGranted in
            if isGranted {
                showSuccessConfetti = true
            }
        }
    }
}

struct PermissionRow: View {
    let title: String
    let description: String
    let iconName: String
    let isGranted: Bool
    let action: () -> Void
    
    @State private var isHovered = false
    @State private var isPressed = false
    @State private var showCheckmark = false
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(isGranted ? Color.green.opacity(0.15) : Color.blue.opacity(0.1))
                    .frame(width: 44, height: 44)
                
                Image(systemName: iconName)
                    .font(.system(size: 20))
                    .foregroundStyle(isGranted ? .green : .blue)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            if isGranted {
                // Animated checkmark
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.2))
                        .frame(width: 32, height: 32)
                        .scaleEffect(showCheckmark ? 1 : 0.5)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.green)
                        .scaleEffect(showCheckmark ? 1 : 0)
                }
                .animation(AnimationConfig.bouncySpring, value: showCheckmark)
                .onAppear {
                    withAnimation(AnimationConfig.bouncySpring.delay(0.2)) {
                        showCheckmark = true
                    }
                }
            } else {
                Button {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                        isPressed = true
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        isPressed = false
                        action()
                    }
                } label: {
                    Text("Grant")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.blue, .blue.opacity(0.8)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        )
                        .shadow(color: .blue.opacity(isHovered ? 0.4 : 0.2), radius: isHovered ? 8 : 4, y: 2)
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.92 : (isHovered ? 1.05 : 1.0))
                .animation(.spring(response: 0.2, dampingFraction: 0.6), value: isPressed)
                .animation(AnimationConfig.quickSpring, value: isHovered)
                .onHover { hovering in
                    isHovered = hovering
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            isGranted 
                                ? Color.green.opacity(0.3) 
                                : (isHovered ? Color.blue.opacity(0.3) : Color.gray.opacity(0.2)),
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
        )
        .scaleEffect(isHovered && !isGranted ? 1.01 : 1.0)
        .animation(AnimationConfig.quickSpring, value: isHovered)
        .animation(AnimationConfig.smoothSpring, value: isGranted)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Animated Button Style
struct AnimatedButtonStyle: ButtonStyle {
    @State private var isHovered = false
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(configuration.isPressed ? 0.02 : 0.05), radius: 2, y: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

#Preview {
    PermissionCheckView()
}
