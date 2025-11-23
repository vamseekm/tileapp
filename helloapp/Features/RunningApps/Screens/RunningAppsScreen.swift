import SwiftUI
import AppKit
import Combine

struct RunningAppsScreen: View {
    @StateObject private var viewModel = RunningAppsViewModel()
    @EnvironmentObject var sideBarService: SideBarService
    @StateObject private var previewOverlay = PreviewOverlayWindow()
    @StateObject private var blurWindow = BackgroundBlurWindow()
    @State private var windowSizeUpdateTask: DispatchWorkItem?
    @State private var hostWindow: NSWindow?
    @State private var isInteractionEnabled: Bool = false
    
    var body: some View {
        ScrollView(showsIndicators: false) {
            if viewModel.isInitialLoadComplete {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.runningApps) { app in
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
                                viewModel.tileWindow(windowID: windowID, position: position)
                            },
                            hoveredWindowTitle: $viewModel.hoveredWindowTitle,
                            hoveredThumbnail: $viewModel.hoveredThumbnail
                        )
                        .environmentObject(sideBarService) // Pass sideBarService down
                        .onHover { hovering in
                            if hovering {
                                viewModel.hoveredAppId = app.id
                            } else if viewModel.hoveredAppId == app.id {
                                viewModel.hoveredAppId = nil
                            }
                        }
                        .allowsHitTesting(isInteractionEnabled)
                        .transition(.opacity.combined(with: .move(edge: sideBarService.position == .right ? .trailing : .leading)))
                    }
                }
                .frame(maxWidth: .infinity, alignment: sideBarService.position == .right ? .trailing : .leading)
                .padding(.vertical, 8)
                .padding(.top, 16)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: viewModel.runningApps)
            }
        }
        .ignoresSafeArea()
        .background(Color.clear)
        .background { WindowAccessor { self.hostWindow = $0 } }
        .onAppear {
            setupWindow()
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
        .onChange(of: viewModel.loadingApps.count) { oldCount, newCount in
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
            } else {
                // Only show blur if we are visible
                blurWindow.show()
            }
        }
        .onChange(of: sideBarService.position) { _, _ in
            updateWindowSize()
        }
        .onChange(of: viewModel.hoveredThumbnail) { _, thumbnail in
            previewOverlay.update(with: thumbnail, anchorWindow: hostWindow)
        }
    }
    
    private func setupWindow() {
        viewModel.startMonitoring()
    }
    
    private func updateWindowSize() {
        guard let window = hostWindow,
              let screen = NSScreen.main else { return }
        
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
            sideBarService.windowFrame = targetFrame
            if sideBarService.isVisible {
                isInteractionEnabled = true
            }
            return
        }
        
        sideBarService.windowFrame = targetFrame
        
        // Disable interaction immediately if hiding or starting animation
        isInteractionEnabled = false
        
        // Use NSAnimationContext for smoother, controlled window resizing
        NSAnimationContext.runAnimationGroup({ context in
            // Match the duration roughly to the SwiftUI spring response (0.3s)
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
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
