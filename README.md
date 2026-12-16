# SimBar

A fast, lightweight macOS menu bar utility for managing iOS Simulators without digging through `xcrun simctl` or Xcode's Devices window.

<p align="center">
  <img src="assets/screenshot-main.png" alt="SimBar menu bar popover" width="420" />
  <img src="assets/screenshot-create.png" alt="SimBar new simulator panel" width="380" />
</p>

## Features

- **At-a-glance telemetry** — See running count, total simulators, total disk usage, and an active segmented bar directly from the menu bar, plus a live running badge next to the menu bar icon.
- **Running section with Shutdown All** — Booted simulators stay pinned at the top. Click any running simulator to focus it in Simulator.app, or shut them all down in one click.
- **Quick simulator controls** — Hover or right-click any simulator to:
  - **Boot**, **Focus**, **Shutdown**, **Clone**, **Erase Content & Settings**, or **Delete**
  - Capture a **Screenshot** (saves to Desktop and copies to your clipboard)
  - Toggle **Light / Dark appearance**
  - **Open URL from Clipboard** (deep links & universal links)
  - Apply or clear a **Clean Status Bar (9:41)** override
  - **Copy UDID**, **Copy Name**, or **Show Data in Finder**
- **Bulk cleanup** — Toggle Select Mode to bulk-delete simulators by runtime, or clean unavailable simulators in one click.
- **Create simulators** — Floating dark panel to create a new simulator (with optional immediate boot) without losing focus when the menu bar popover closes.
- **Native & zero dependencies** — Pure SwiftUI + AppKit with built-in **Launch at Login** (`SMAppService`).

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode with `xcrun simctl` available

## Install

### Quick Install (Command Line)

```sh
git clone https://github.com/travispamaral/SimBar.git
cd SimBar
./scripts/install.sh
```

This builds a Release binary in a temporary directory, installs `SimBar.app` into `/Applications`, and launches it in your menu bar. No extra tools (like Homebrew or XcodeGen) are required.

### Build in Xcode

1. Clone the repository and open `SimBar.xcodeproj`.
2. Press **Cmd + R** to run, or build Release and copy `SimBar.app` to `/Applications`.

> **Note:** If you edit `project.yml`, regenerate `SimBar.xcodeproj` with [XcodeGen](https://github.com/yonaskolb/XcodeGen): `xcodegen generate`.

### Uninstall

Quit SimBar from the menu bar popover, then remove the app:

```sh
rm -rf /Applications/SimBar.app
```

## Privacy & Security

- **100% local** — No network requests, analytics, or telemetry.
- **Zero third-party dependencies** — Uses only Apple system frameworks (`SwiftUI`, `AppKit`, `ServiceManagement`).
- **Safe process execution** — Invokes `/usr/bin/xcrun simctl` and `/usr/bin/open` directly via `Process` with explicit argument arrays (no shell interpolation). Device metadata comes from a single `simctl list devices --json` call.

## License

MIT — see [LICENSE](LICENSE).
