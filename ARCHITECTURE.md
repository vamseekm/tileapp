# HelloApp Architecture Documentation

This document describes the high-level architecture, key components, and data flow of the HelloApp application.

## Overview

HelloApp is a macOS utility that provides a sidebar interface for managing running applications and their windows. It uses **SwiftUI** for the user interface and relies heavily on macOS system APIs (**ScreenCaptureKit**, **CoreGraphics**, **Accessibility API**, **NSWorkspace**) to detect, capture, and manipulate windows.

## Key Components

### 1. Core Services (`Core/Services/`)

The application logic is encapsulated in several singleton-like or static services:

- **AppCoordinator**: The central state object that manages the application's high-level state, specifically tracking whether necessary permissions (Screen Recording, Accessibility) are granted. It determines which root view to show.
- **PermissionsService**: Handles checking and requesting system permissions.
  - `checkScreenRecordingPermission()`: Uses `CGPreflightScreenCaptureAccess`.
  - `checkAccessibilityPermission()`: Uses `AXIsProcessTrusted`.
- **WindowDetectionService**: Provides low-level wrappers around `CGWindowListCopyWindowInfo` to identify windows belonging to specific processes and filter out invalid or off-screen windows.
- **WindowCaptureService**: Responsible for capturing visual thumbnails of windows.
  - Uses **ScreenCaptureKit** (`SCShareableContent`) to find capture targets.
  - On macOS 14+, uses `SCScreenshotManager.captureImage` for efficient, single-frame capture.
  - On older versions (or fallback), uses `SCStream` to capture a single frame.
- **ThumbnailCacheService**: Manages caching of captured window thumbnails to improve performance and reduce flickering (referenced in ViewModel).
- **SideBarService**: Manages the visibility and "sidebar" behavior of the main window.
  - Monitors global mouse position using `NSEvent.mouseLocation`.
  - Toggles visibility when the mouse hovers near the left edge of the screen.
  - Handles auto-hiding logic.

### 2. Data Models (`Core/Models/`)

- **RunningApp**: Represents a running application process (Name, Bundle ID, Process ID, App Icon).
- **WindowThumbnail**: Represents a specific window within an app (Window ID, Frame, Snapshot Image, Title). Implements `Equatable` to efficiently detect changes.

### 3. Features

#### Main Feature (`Features/Main/`)
- **RootView**: The entry point for the UI. It observes `AppCoordinator` and switches between `PermissionCheckView` (if permissions are missing) and `RunningAppsScreen` (the main app interface).

#### Running Apps Feature (`Features/RunningApps/`)
- **RunningAppsScreen**: The primary view. It displays the list of apps and thumbnails. It observes `RunningAppsViewModel` and `SideBarService` to react to state changes.
- **RunningAppsViewModel**: The "brain" of the main feature.
  - **Polling Loop**: Periodically (every 0.5s) checks for updates.
  - **Event Handling**: Observes `NSWorkspace` notifications (App Launch, Terminate, Activate) to trigger immediate updates.
  - **Coordination**: Calls `WindowDetectionService` to find windows and `WindowCaptureService` to generate thumbnails.
  - **Window Actions**: Exposes methods to focus (`WindowFocusService`) or tile (`WindowTilingService`) windows.
- **Views**: Contains sub-components like `AppRowView`, `ThumbnailGridView`, and `PreviewOverlayWindow` (the large preview on hover).

## Data Flow & Interaction

### App Startup
1. `helloappApp` initializes and terminates any other running instances of the app.
2. `AppCoordinator` initializes `PermissionsService`.
3. `RootView` checks `AppCoordinator.permissionsGranted`.
   - **False**: Shows `PermissionCheckView`.
   - **True**: Shows `RunningAppsScreen`.

### Window Detection & Update Loop
1. `RunningAppsViewModel` starts a monitoring task.
2. **Poll**: Every 0.5 seconds, or when triggered by `NSWorkspace` notifications:
   - Fetches list of running apps via `NSWorkspace`.
   - Fetches raw window list via `WindowDetectionService`.
   - Compares with current state (`runningApps`).
   - **Diffing**: Identifies new apps, closed apps, new windows, or closed windows.
3. **Capture**:
   - For new or changed windows, `WindowCaptureService.captureThumbnails` is called.
   - Thumbnails are updated in the ViewModel and cached.
4. **UI Update**: The `RunningAppsScreen` updates its list. `WindowSizeCalculator` determines the new window height based on content.

### Sidebar Interaction
1. `SideBarService` runs a timer to check mouse coordinates.
2. If `mouse.x` is near 0 (left edge), `isVisible` becomes `true`.
3. `RunningAppsScreen` animates the window frame from off-screen (hiddenX) to on-screen (visibleX).

### Window Actions
1. User clicks a thumbnail.
2. `RunningAppsViewModel.focusWindow` is called.
3. `WindowFocusService` activates the app and brings the specific window to front.
4. ViewModel triggers a refresh to update "Last Accessed" timestamps.

## Technical Constraints & Decisions

- **Polling vs Events**: While `NSWorkspace` notifications handle app lifecycle well, window changes (opening a new window within an app) don't always trigger system notifications. Thus, a hybrid approach (Events + Polling) is used to ensure consistency.
- **ScreenCaptureKit**: Used over the older `CGWindowListCreateImage` for better performance and modern macOS support.
- **Sandboxing**: The app requires `Screen Recording` permission to capture windows and `Accessibility` permission to control them (focus/move).

