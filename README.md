# TileApp

A native macOS sidebar utility for previewing, switching, and tiling open application windows across displays.

> **Built with [Google Antigravity](https://antigravity.google/)** — this application was written using Antigravity.

## Features

- **Edge-Triggered Sidebar**: Hover near the left or right edge of any connected display to reveal the sidebar. Press `Esc` or move your cursor away to hide it automatically.
- **Window Thumbnails & Hover Preview**: Displays thumbnails for every open window—positioned proportionally within a miniature screen frame—captured via `ScreenCaptureKit`, along with a larger preview overlay on hover.
- **3×3 Quick Window Tiling**: Hover over a window thumbnail to access a 3×3 tiling grid and snap windows to:
  - Left / Right halves
  - Top / Bottom halves
  - Top-Left, Top-Right, Bottom-Left, Bottom-Right quadrants
  - Full screen (fills the active display's visible frame)
- **Fast Window Controls**: Click a thumbnail to focus and raise a specific window, or close individual windows directly from the thumbnail overlay.
- **Custom Ordering & Sorting**: Drag and drop apps in the sidebar to save a custom order, or enable sorting by most recently accessed.
- **Multi-Display Support**: Automatically places edge triggers on every screen, highlights windows belonging to the active display, and adapts when display configurations change.
- **Menu Bar & Settings**: Accessible from the menu bar to flip the sidebar between left and right edges and configure:
  - **General**: Launch at login (`SMAppService`)
  - **Appearance**: Sidebar background style (`Transparent`, `Semi-transparent`, or `Opaque`)
  - **Behavior**: Sort apps and windows by last accessed time

## Requirements

- **macOS 14.0+**
- **Xcode** (Swift 5)
- **macOS Permissions** (guided on first launch):
  - **Screen Recording** — required to capture window thumbnails and previews via `ScreenCaptureKit`.
  - **Accessibility** — required to focus, move, resize, tile, and close windows of other applications.

## Getting Started

1. Clone the repository:
   ```bash
   git clone git@github.com:vamseekm/tileapp.git
   cd tileapp
   ```
2. Open `helloapp.xcodeproj` in Xcode.
3. Select the `helloapp` scheme and press **⌘R** to build and run.
   - Or build from the command line:
     ```bash
     xcodebuild -project helloapp.xcodeproj -scheme helloapp build
     ```
4. Grant **Screen Recording** and **Accessibility** permissions when prompted in the app.

## Project Structure

```text
helloapp/
├── helloappApp.swift          # App entry point, window scenes, and MenuBarExtra
├── Core/
│   ├── Constants/             # Layout, timing, threshold, and UserDefaults constants
│   ├── Models/                # RunningApp and WindowThumbnail models
│   ├── Protocols/             # Window detection and capture protocols
│   ├── Services/              # AppCoordinator, WindowDetectionService, WindowCaptureService, ThumbnailCacheService, AXWindowUtils
│   └── Utilities/             # Coordinate conversion, animations, AppKit bridges, and reusable components
└── Features/
    ├── Main/                  # RootView switching between permissions and sidebar
    ├── Permissions/           # PermissionsService and PermissionCheckView
    ├── RunningApps/           # RunningAppsScreen, ViewModel, thumbnail/tiling views, and focus/tiling/sorting services
    ├── Settings/              # AppSettings and SettingsView
    └── SideBar/               # SideBarService and EdgeTriggerWindow
```

For more details on the internal design and data flow, see [ARCHITECTURE.md](ARCHITECTURE.md).
