<div align="center">

# ScrollSplit

**English** | [简体中文](README.zh-CN.md)

A minimalist native macOS menu bar utility that keeps **Trackpad scrolling Natural** and **Mouse wheel scrolling Classic** automatically — no more toggling System Settings every time you switch devices.

[![macOS 13+](https://img.shields.io/badge/macOS-13.0%2B-blue)](#requirements)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-orange)](#build-from-source)
[![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)
[![Latest Release](https://img.shields.io/github/v/release/jinchunyang97/ScrollSplit)](https://github.com/jinchunyang97/ScrollSplit/releases/latest)

</div>

---

## Why ScrollSplit?

macOS ties the **Natural scrolling** switch globally across both your trackpad and external mouse. Most users want:

- **Trackpad**: Natural scrolling (two fingers up moves content up)
- **Mouse wheel**: Classic scrolling (rolling wheel down scrolls page down)

**ScrollSplit** sits quietly in your menu bar with **just one toggle** and automatically adapts to whatever macOS's global Natural Scrolling setting is currently set to.

---

## Features

- **Minimalist Menu Bar UI**: Only one toggle (`Enable (Trackpad Natural · Mouse Classic)`), `Launch at Login`, and `Quit`. No Dock icon, no bloat, no extra windows.
- **Auto-Adapts to macOS Settings**: Watches `com.apple.swipescrolldirection` (`SwipeScrollDirectionDidChangeNotification`), so Trackpad stays Natural and Mouse stays Classic regardless of whether macOS Natural Scrolling is On or Off.
- **Accurate Device Detection**: Distinguishes continuous touch surfaces (built-in Trackpad, Magic Trackpad, Magic Mouse touch) from discrete mouse wheels via `scrollWheelEventIsContinuous`, `scrollPhase`, and `momentumPhase` without breaking native trackpad gestures or inertia.
- **Full-Precision Event Inversion**: Updates `DeltaAxis`, `FixedPtDeltaAxis`, and `PointDeltaAxis` cleanly across both vertical and horizontal axes (including `Shift + Wheel`), compatible with browsers, Electron apps, terminals, and native apps.
- **Resilient & Lightweight**: Pure Swift + AppKit + CoreGraphics (~270 KB binary), automatic recovery from event-tap timeouts and sleep/wake, single-instance protection, and native `SMAppService` Launch at Login.

---

## Download & Install

### Option 1: Direct Download (Recommended)

1. Go to [**Releases**](https://github.com/jinchunyang97/ScrollSplit/releases/latest) and download **`ScrollSplit-v1.0.0-macOS.dmg`** (or `.zip`) — Universal Binary for both **Apple Silicon** and **Intel** Macs.
2. Open the `.dmg` and drag **`ScrollSplit.app`** into **`Applications`**.
3. Launch **`ScrollSplit.app`**.

> **Note on macOS Gatekeeper**: Because this open-source build is not notarized with a paid Apple Developer ID certificate, macOS may show *"ScrollSplit cannot be opened / is damaged"* on first launch after downloading from the web. You can clear the download quarantine flag once in Terminal:
> ```bash
> xattr -dr com.apple.quarantine /Applications/ScrollSplit.app
> ```
> Then open `ScrollSplit.app` normally (or build locally from source below).

### Option 2: Build from Source

Requires macOS 13.0+ and Xcode / Swift 6.0+ command line tools:

```bash
git clone https://github.com/jinchunyang97/ScrollSplit.git
cd ScrollSplit

# Run unit tests
swift test

# Build, sign, and install to /Applications/ScrollSplit.app
./scripts/build-app.sh --install

# Launch
open /Applications/ScrollSplit.app
```

> `scripts/build-app.sh` automatically signs with your local `Apple Development` / `Developer ID Application` certificate if available (falling back to ad-hoc signing), keeping Accessibility permissions intact across rebuilds.

---

## First-Run Permission Setup

1. On first launch, macOS prompts for **Accessibility** permission.
2. Enable **`ScrollSplit`** in **System Settings → Privacy & Security → Accessibility** (shown as *Device Control & Data Access* on newer macOS versions).
3. ScrollSplit activates automatically within 1.5 seconds — no restart needed.
4. Optionally check **Launch at Login** from the menu bar icon.

---

## FAQ

### Can this work without Accessibility permission?

No — this is enforced by macOS itself. Intercepting and rewriting global scroll events per device requires an active CoreGraphics Event Tap (`CGEventTap`), which macOS strictly gates behind **Accessibility (TCC)** authorization (the same permission required by LinearMouse, Mos, Scroll Reverser, and Mac Mouse Fix).

The only truly permission-free alternatives are:
1. Using a mouse with onboard hardware memory (e.g., certain Logitech / Razer models) where wheel inversion is saved into the mouse firmware itself.
2. Toggling macOS's global Natural Scrolling switch (which changes both trackpad and mouse together).

### What about Apple Magic Mouse?

Apple Magic Mouse uses a continuous touch surface rather than a notched wheel, so macOS reports it identically to a trackpad (keeping natural scrolling). Standard USB, Bluetooth, and 2.4 GHz wheel mice are automatically detected as mouse wheels.

---

## Project Structure

```text
ScrollSplit/
├── Package.swift
├── .github/workflows/
│   ├── ci.yml                     # Runs unit tests on macOS
│   └── release.yml                # Builds universal .dmg/.zip and publishes GitHub Releases
├── scripts/
│   ├── build-app.sh               # Release build, icon generation, code signing, .dmg/.zip packaging
│   └── generate-icon.swift        # Generates AppIcon.icns via CoreGraphics
├── Sources/
│   ├── ScrollSplitCore/
│   │   ├── ScrollDirection.swift       # ScrollDirection, ScrollDeviceKind & diagnostics types
│   │   ├── ScrollSettings.swift        # UserDefaults store & system natural-scroll reader
│   │   ├── ScrollEventProcessor.swift  # Device classification, decision logic & safe CGEvent mutation
│   │   └── ScrollEventTap.swift        # CGEventTap lifecycle & timeout/wake recovery
│   └── ScrollSplitApp/
│       ├── main.swift
│       ├── AppDelegate.swift           # Minimal menu bar UI, single-instance guard & permission polling
│       ├── LaunchAtLoginManager.swift  # Native SMAppService Launch at Login
│       └── Localization.swift          # Automatic English / Simplified Chinese localization
└── Tests/
    └── ScrollSplitCoreTests/
        └── ScrollSplitCoreTests.swift  # Core logic & real CGEvent unit tests
```

---

## License

MIT License. See [LICENSE](LICENSE).
