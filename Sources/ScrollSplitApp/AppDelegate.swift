import AppKit
import Foundation
import ScrollSplitCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settingsStore = ScrollSettingsStore()
    private let systemDirectionReader = MacOSSystemScrollDirectionReader()
    private lazy var eventTap = ScrollEventTap(
        settings: settingsStore.load(),
        systemDirectionReader: systemDirectionReader
    )

    private var settings: ScrollSettings = .standard
    private var statusItem: NSStatusItem?
    private let menu = NSMenu()
    private var permissionPollTimer: Timer?

    private let permissionItem = NSMenuItem(
        title: L10n.grantPermissionMenuTitle,
        action: #selector(requestAccessibilityPermission),
        keyEquivalent: ""
    )
    private let toggleItem = NSMenuItem(
        title: L10n.toggleMenuTitle,
        action: #selector(toggleEnabled),
        keyEquivalent: "e"
    )
    private let launchAtLoginItem = NSMenuItem(
        title: L10n.launchAtLoginMenuTitle,
        action: #selector(toggleLaunchAtLogin),
        keyEquivalent: ""
    )
    private let quitItem = NSMenuItem(
        title: L10n.quitMenuTitle,
        action: #selector(quitApp),
        keyEquivalent: "q"
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ensureSingleInstance() else {
            NSApp.terminate(nil)
            return
        }

        // Always enforce normal mode: Trackpad Natural + Mouse Classic; only persist enable toggle.
        let saved = settingsStore.load()
        settings = ScrollSettings(isEnabled: saved.isEnabled)
        eventTap.updateSettings(settings)

        setupStatusItem()
        observeSystemNotifications()

        let alreadyTrusted = ScrollEventTap.isAccessibilityTrusted(prompt: false)
        startEventTapIfPossible(promptForPermission: !alreadyTrusted)
        refreshUI()
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionPollTimer?.invalidate()
        eventTap.stop()
    }

    // MARK: - Single Instance Guard

    private func ensureSingleInstance() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else {
            return true
        }
        let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
        let others = running.filter { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
        return others.isEmpty
    }

    // MARK: - Status Item & Minimal Menu

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item

        menu.delegate = self
        menu.autoenablesItems = false

        for menuItem in [permissionItem, toggleItem, launchAtLoginItem, quitItem] {
            menuItem.target = self
        }

        menu.addItem(permissionItem)
        menu.addItem(toggleItem)
        menu.addItem(launchAtLoginItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)

        item.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        eventTap.refreshSystemNaturalScrolling()
        if !eventTap.isRunning && ScrollEventTap.isAccessibilityTrusted(prompt: false) {
            startEventTapIfPossible(promptForPermission: false)
        } else {
            eventTap.ensureEnabled()
        }
        refreshUI()
    }

    private func refreshUI() {
        let isTrusted = ScrollEventTap.isAccessibilityTrusted(prompt: false)
        let isActive = isTrusted && settings.isEnabled && eventTap.isRunning

        permissionItem.isHidden = isTrusted
        toggleItem.state = settings.isEnabled ? .on : .off

        launchAtLoginItem.isEnabled = LaunchAtLoginManager.isSupported
        launchAtLoginItem.state = LaunchAtLoginManager.isEnabled ? .on : .off

        updateStatusIcon(isTrusted: isTrusted, isActive: isActive)
    }

    private func updateStatusIcon(isTrusted: Bool, isActive: Bool) {
        guard let button = statusItem?.button else { return }

        let symbolName: String
        let tooltip: String
        if !isTrusted {
            symbolName = "exclamationmark.triangle"
            tooltip = L10n.statusNeedsPermission
        } else if isActive {
            symbolName = "computermouse.fill"
            tooltip = L10n.statusRunning
        } else {
            symbolName = "computermouse"
            tooltip = L10n.statusPaused
        }

        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: L10n.appName) {
            image.isTemplate = true
            button.image = image
            button.title = ""
            button.alphaValue = isActive || !isTrusted ? 1.0 : 0.5
        } else {
            button.title = "⇅"
        }

        button.toolTip = tooltip
    }

    // MARK: - Event Tap Lifecycle & Notifications

    private func startEventTapIfPossible(promptForPermission: Bool) {
        if promptForPermission {
            _ = ScrollEventTap.isAccessibilityTrusted(prompt: true)
        }

        do {
            try eventTap.start()
            stopPermissionPolling()
        } catch let error where error == .accessibilityPermissionRequired {
            startPermissionPolling()
        } catch {
            // Will retry on next wake or menu open.
        }
    }

    private func startPermissionPolling() {
        guard permissionPollTimer == nil else { return }
        permissionPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if ScrollEventTap.isAccessibilityTrusted(prompt: false) {
                    self.startEventTapIfPossible(promptForPermission: false)
                    self.refreshUI()
                }
            }
        }
    }

    private func stopPermissionPolling() {
        permissionPollTimer?.invalidate()
        permissionPollTimer = nil
    }

    private func observeSystemNotifications() {
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleSystemScrollDirectionChanged),
            name: Notification.Name("SwipeScrollDirectionDidChangeNotification"),
            object: nil
        )

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleSystemScrollDirectionChanged() {
        eventTap.refreshSystemNaturalScrolling()
        refreshUI()
    }

    @objc private func handleSystemDidWake() {
        eventTap.refreshSystemNaturalScrolling()
        if eventTap.isRunning {
            eventTap.ensureEnabled()
        } else {
            startEventTapIfPossible(promptForPermission: false)
        }
        refreshUI()
    }

    // MARK: - Menu Actions

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
        settingsStore.save(settings)
        eventTap.updateSettings(settings)
        if settings.isEnabled && !eventTap.isRunning {
            startEventTapIfPossible(promptForPermission: false)
        }
        refreshUI()
    }

    @objc private func toggleLaunchAtLogin() {
        _ = LaunchAtLoginManager.setEnabled(!LaunchAtLoginManager.isEnabled)
        refreshUI()
    }

    @objc private func requestAccessibilityPermission() {
        _ = ScrollEventTap.isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        startPermissionPolling()
        refreshUI()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
