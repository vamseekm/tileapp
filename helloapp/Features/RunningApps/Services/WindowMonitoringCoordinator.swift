//
//  WindowMonitoringCoordinator.swift
//  helloapp
//
//  Coordinates window monitoring through polling and system notifications.
//  Extracted from RunningAppsViewModel for better separation of concerns.
//

import AppKit
import Combine

/// Delegate protocol for receiving monitoring events
protocol WindowMonitoringDelegate: AnyObject {
    /// Called when a periodic check should be performed
    func monitoringDidRequestUpdate() async

    /// Called when an app is launched
    func monitoringDidDetectAppLaunch(_ app: NSRunningApplication) async

    /// Called when an app is terminated
    func monitoringDidDetectAppTerminate(_ app: NSRunningApplication)

    /// Called when an app's state changes (hide/unhide/activate/deactivate)
    func monitoringDidDetectAppStateChange(_ app: NSRunningApplication) async
}

/// Coordinates window monitoring through polling and system notifications
final class WindowMonitoringCoordinator {
    weak var delegate: WindowMonitoringDelegate?

    private var cancellables = Set<AnyCancellable>()
    private var monitorTask: Task<Void, Never>?
    private var isScreenConfiguring = false
    private var screenConfigResetTask: DispatchWorkItem?

    /// Whether the GUI is hidden (minimizes polling when true)
    var isGuiHidden: Bool = false

    /// Whether there's an active hover (keeps polling active even when hidden)
    var hasActiveHover: Bool = false

    // MARK: - Lifecycle

    deinit {
        stopMonitoring()
    }

    // MARK: - Public Methods

    /// Starts the monitoring system
    @MainActor
    func startMonitoring() {
        stopMonitoring()

        // Initial update
        Task { await delegate?.monitoringDidRequestUpdate() }

        // Setup observers for NSWorkspace notifications
        setupObservers()

        // Start polling task
        monitorTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(AppConstants.Window.pollInterval * 1_000_000_000))
                if !Task.isCancelled {
                    if !isGuiHidden || hasActiveHover {
                        await delegate?.monitoringDidRequestUpdate()
                    }
                }
            }
        }
    }

    /// Stops the monitoring system
    func stopMonitoring() {
        cancellables.removeAll()
        monitorTask?.cancel()
        monitorTask = nil
    }

    /// Whether updates should be skipped (e.g., during screen reconfiguration)
    var shouldSkipUpdates: Bool {
        isScreenConfiguring
    }

    // MARK: - Private Methods

    private func setupObservers() {
        let center = NSWorkspace.shared.notificationCenter

        // GUI visibility tracking
        center.publisher(for: NSApplication.didHideNotification)
            .sink { [weak self] _ in self?.isGuiHidden = true }
            .store(in: &cancellables)

        center.publisher(for: NSApplication.didUnhideNotification)
            .sink { [weak self] _ in self?.isGuiHidden = false }
            .store(in: &cancellables)

        // App launch/terminate
        center.publisher(for: NSWorkspace.didLaunchApplicationNotification)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                Task { await self.delegate?.monitoringDidDetectAppLaunch(app) }
            }
            .store(in: &cancellables)

        center.publisher(for: NSWorkspace.didTerminateApplicationNotification)
            .sink { [weak self] notification in
                guard let self = self,
                      let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                self.delegate?.monitoringDidDetectAppTerminate(app)
            }
            .store(in: &cancellables)

        // App state changes (trigger thumbnail refresh)
        let refreshEvents = [
            NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
            NSWorkspace.didDeactivateApplicationNotification
        ]

        for event in refreshEvents {
            center.publisher(for: event)
                .sink { [weak self] notification in
                    guard let self = self,
                          let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
                    Task { await self.delegate?.monitoringDidDetectAppStateChange(app) }
                }
                .store(in: &cancellables)
        }

        // Screen configuration changes
        center.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in
                self?.handleScreenParametersChange()
            }
            .store(in: &cancellables)
    }

    @MainActor
    private func handleScreenParametersChange() {
        print("WindowMonitoringCoordinator: Screen parameters changed. Pausing monitoring.")
        isScreenConfiguring = true

        screenConfigResetTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            print("WindowMonitoringCoordinator: Resuming monitoring.")
            self?.isScreenConfiguring = false
            Task { await self?.delegate?.monitoringDidRequestUpdate() }
        }
        screenConfigResetTask = task

        DispatchQueue.main.asyncAfter(deadline: .now() + AppConstants.Window.screenConfigurationDelay, execute: task)
    }
}
