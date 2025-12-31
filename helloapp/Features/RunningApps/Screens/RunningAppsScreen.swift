import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers

struct RunningAppsScreen: View {
    @StateObject private var viewModel = RunningAppsViewModel()
    @EnvironmentObject var sideBarService: SideBarService
    @ObservedObject private var settings = AppSettings.shared
    @StateObject private var previewOverlay = PreviewOverlayWindow()
    @StateObject private var blurWindow = BackgroundBlurWindow()
    @State private var windowSizeUpdateTask: DispatchWorkItem?
    @State private var hostWindow: NSWindow?
    @State private var isInteractionEnabled: Bool = false
    @State private var hasAppeared: Bool = false
    @State private var draggingAppId: String? = nil
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            if viewModel.isInitialLoadComplete {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(viewModel.runningApps.enumerated()), id: \.element.id) { index, app in
                        AppRowView(
                            app: app,
                            isLoading: viewModel.loadingApps.contains(app.id),
                            thumbnails: viewModel.windowThumbnails[app.id],
                            onThumbnailClick: { windowID in
                                viewModel.focusWindow(windowID: windowID)
                            },
                            onCloseWindow: { windowID in
                                viewModel.closeWindow(windowID: windowID)
                            },
                            onTileWindow: { windowID, position in
                                viewModel.tileWindow(windowID: windowID, position: position, targetScreen: sideBarService.activeScreen)
                            },
                            onDragStarted: {
                                self.draggingAppId = app.id
                            },
                            hoveredWindowTitle: $viewModel.hoveredWindowTitle,
                            hoveredThumbnail: $viewModel.hoveredThumbnail
                        )
                        .environmentObject(sideBarService) // Pass sideBarService down
                        .onHover { hovering in
                            withAnimation(AnimationConfig.quickSpring) {
                                sideBarService.isHoveringSideBar = hovering // Sync with SideBarService
                                if hovering {
                                    viewModel.hoveredAppId = app.id
                                } else if viewModel.hoveredAppId == app.id {
                                    viewModel.hoveredAppId = nil
                                }
                            }
                        }
                        .allowsHitTesting(isInteractionEnabled)
                        .opacity(draggingAppId == app.id ? 0.5 : 1.0)
                        .onDrop(of: [UTType.text], delegate: AppDropDelegate(
                            appId: app.id,
                            viewModel: viewModel,
                            draggingAppId: $draggingAppId
                        ))
                        .transition(
                            .asymmetric(
                                insertion: .opacity
                                    .combined(with: .scale(scale: 0.95))
                                    .combined(with: .offset(x: sideBarService.position == .right ? 30 : -30)),
                                removal: .opacity
                                    .combined(with: .scale(scale: 0.95))
                            )
                        )
                    }
                }
                .frame(maxWidth: .infinity, alignment: sideBarService.position == .right ? .trailing : .leading)
                .padding(.vertical, 8)
                .padding(.top, 16)
                .animation(AnimationConfig.smoothSpring, value: viewModel.runningApps.map { $0.id })
            } else {
                // Loading state
                VStack(spacing: 16) {
                    LoadingDotsView(dotCount: 3, dotSize: 8, color: .white.opacity(0.6))
                    Text("Loading apps...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, 100)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        .ignoresSafeArea()
        .background(sidebarBackground)
        .clipShape(sidebarShape)
        .overlay {
            sidebarShape
                .stroke(Color.white.opacity(0.2), lineWidth: 1)
        }
        .background { WindowAccessor { self.hostWindow = $0 } }
        .onAppear {
            setupWindow()
            withAnimation(AnimationConfig.smoothSpring.delay(0.1)) {
                hasAppeared = true
            }
        }
        .onDisappear {
            viewModel.stopMonitoring()
            previewOverlay.hide()
            blurWindow.hide()
        }
        .onChange(of: viewModel.isInitialLoadComplete) { _, isComplete in
            if isComplete {
                updateWindowSizeDelayed(delay: 0.1)
                
                // Trigger intro animation once content is ready
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    sideBarService.playIntroAnimation()
                }
            }
        }
        .onChange(of: viewModel.runningApps.count) { _, _ in
            if viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.maxThumbnailCount) { _, _ in
            if viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.loadingApps.count) { _, newCount in
            if newCount == 0 && viewModel.isInitialLoadComplete {
                updateWindowSizeDelayed(delay: 0.1)
            }
        }
        .onChange(of: viewModel.hoveredAppId) { _, newAppId in
            if viewModel.isInitialLoadComplete {
                if newAppId == nil {
                    // Reduced delay to minimize visual jank while keeping basic debounce
                    updateWindowSizeDelayed(delay: 0.05)
                } else {
                    updateWindowSizeDelayed(delay: 0)
                }
            }
        }
        .onChange(of: sideBarService.isVisible) { _, isVisible in
            updateWindowSize()
            if !isVisible {
                previewOverlay.hide()
                blurWindow.hide()
                // Clear hover state to prevent preview from reopening
                viewModel.hoveredThumbnail = nil
                viewModel.hoveredAppId = nil
            } else {
                // Only show blur if we are visible
                blurWindow.show()
            }
        }
        .onChange(of: sideBarService.position) { _, _ in
            updateWindowSize()
        }
        .onChange(of: viewModel.hoveredThumbnail) { _, thumbnail in
            // Only show preview if sidebar is visible
            if sideBarService.isVisible {
                previewOverlay.update(with: thumbnail, anchorWindow: hostWindow)
            } else if thumbnail != nil {
                // If we somehow got a thumbnail update while hidden, ensure we hide
                previewOverlay.hide()
            }
        }
    }
    
    private func setupWindow() {
        viewModel.startMonitoring()
    }

    private var sidebarShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: sideBarService.position == .right ? AppConstants.Layout.sidebarCornerRadius : 0,
            bottomLeadingRadius: sideBarService.position == .right ? AppConstants.Layout.sidebarCornerRadius : 0,
            bottomTrailingRadius: sideBarService.position == .left ? AppConstants.Layout.sidebarCornerRadius : 0,
            topTrailingRadius: sideBarService.position == .left ? AppConstants.Layout.sidebarCornerRadius : 0
        )
    }

    @ViewBuilder
    private var sidebarBackground: some View {
        switch settings.sidebarOpacity {
        case .transparent:
            Color.clear
        case .semiTransparent:
            Rectangle().fill(.ultraThinMaterial).opacity(0.6)
        case .opaque:
            Rectangle().fill(Color(nsColor: .windowBackgroundColor))
        }
    }

    private func updateWindowSize() {
        guard let window = hostWindow else { return }
        
        // Determine which screen to use:
        // 1. If sidebar is visible, use the active screen tracked by service (where the user triggered it)
        // 2. If sidebar is hiding/hidden, use the screen the window is currently on to avoid flying across displays
        // 3. Fallback to main screen
        let targetScreen = (sideBarService.isVisible ? sideBarService.activeScreen : window.screen) ?? NSScreen.main
        guard let screen = targetScreen else { return }
        
        let isRightAligned = sideBarService.position == .right
        
        let size = WindowSizeCalculator.calculateSize(
            appCount: viewModel.runningApps.count,
            maxThumbnailCount: viewModel.maxThumbnailCount,
            screenFrame: screen.visibleFrame,
            hasHoveredApp: viewModel.hoveredAppId != nil,
            isRightAligned: isRightAligned
        )
        
        let visibleX = size.position.x
        // Calculate hiddenX based on alignment
        let hiddenX: CGFloat
        if isRightAligned {
             hiddenX = screen.frame.maxX
        } else {
             hiddenX = screen.frame.minX - size.width
        }
        
        let targetX = sideBarService.isVisible ? visibleX : hiddenX
        
        let targetFrame = NSRect(x: targetX, y: size.position.y, width: size.width, height: size.height)
        
        // If frame hasn't changed, skip animation and interaction disable to prevent flicker
        if window.frame == targetFrame {
            if sideBarService.isVisible {
                isInteractionEnabled = true
            }
            return
        }
        
        // Disable interaction immediately if hiding or starting animation
        isInteractionEnabled = false
        
        // Use NSAnimationContext for smoother, controlled window resizing
        NSAnimationContext.runAnimationGroup({ context in
            // Match the duration roughly to the SwiftUI spring response
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().setFrame(
                targetFrame,
                display: true
            )
        }, completionHandler: {
            // Re-enable interaction only if visible and animation completed
            if self.sideBarService.isVisible {
                self.isInteractionEnabled = true
            }
        })
    }
    
    private func updateWindowSizeDelayed(delay: TimeInterval = 0.1) {
        windowSizeUpdateTask?.cancel()
        
        let workItem = DispatchWorkItem {
            self.updateWindowSize()
        }
        
        windowSizeUpdateTask = workItem
        
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }
}

#Preview {
    RunningAppsScreen()
        .environmentObject(SideBarService())
}

// MARK: - Drop Delegate for App Reordering

struct AppDropDelegate: DropDelegate {
    let appId: String
    let viewModel: RunningAppsViewModel
    @Binding var draggingAppId: String?
    
    func performDrop(info: DropInfo) -> Bool {
        DispatchQueue.main.async {
            draggingAppId = nil
        }
        return true
    }
    
    func dropEntered(info: DropInfo) {
        guard let dragging = draggingAppId,
              dragging != appId,
              !AppSettings.shared.sortByLastAccessed else { return }
        
        withAnimation(AnimationConfig.smoothSpring) {
            viewModel.moveApp(fromId: dragging, toId: appId)
        }
    }
    
    func dropUpdated(info: DropInfo) -> DropProposal? {
        // Only allow move if sortByLastAccessed is disabled
        if AppSettings.shared.sortByLastAccessed {
            return DropProposal(operation: .forbidden)
        }
        return DropProposal(operation: .move)
    }
    
    func dropExited(info: DropInfo) {
        // Optional cleanup
    }
    
    func validateDrop(info: DropInfo) -> Bool {
        return draggingAppId != nil && !AppSettings.shared.sortByLastAccessed
    }
}
