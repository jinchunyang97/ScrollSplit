import AppKit
import Foundation
import ScrollSplitCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private static let reopenNotificationName = Notification.Name("com.jincy97.ScrollSplit.reopen")
    private static let onboardingCompletedKey = "ScrollSplit.hasCompletedOnboarding"
    private static let autoLoginConfiguredKey = "ScrollSplit.hasAutoConfiguredLaunchAtLogin"

    private let settingsStore = ScrollSettingsStore()
    private let systemDirectionReader = MacOSSystemScrollDirectionReader()
    private lazy var eventTap = ScrollEventTap(
        settings: settingsStore.load(),
        systemDirectionReader: systemDirectionReader
    )
    private let guideWindowController = GuideWindowController()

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
        keyEquivalent: ""
    )
    private let launchAtLoginItem = NSMenuItem(
        title: L10n.launchAtLoginMenuTitle,
        action: #selector(toggleLaunchAtLogin),
        keyEquivalent: ""
    )
    private let quitItem = NSMenuItem(
        title: L10n.quitMenuTitle,
        action: #selector(quitApp),
        keyEquivalent: ""
    )

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ensureSingleInstance() else {
            DistributedNotificationCenter.default().postNotificationName(
                Self.reopenNotificationName,
                object: nil,
                userInfo: nil,
                deliverImmediately: true
            )
            NSApp.terminate(nil)
            return
        }

        let saved = settingsStore.load()
        settings = ScrollSettings(isEnabled: saved.isEnabled)
        eventTap.updateSettings(settings)

        setupGuideWindowBindings()
        setupStatusItem()
        observeSystemNotifications()

        let alreadyTrusted = ScrollEventTap.isAccessibilityTrusted(prompt: false)
        startEventTapIfPossible(promptForPermission: false)
        if alreadyTrusted {
            enableLaunchAtLoginOnceIfNeeded()
        }
        refreshUI()

        let hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Self.onboardingCompletedKey)
        if !alreadyTrusted || !hasCompletedOnboarding {
            guideWindowController.showWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        refreshUI()
        guideWindowController.showWindow()
        return true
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

    // MARK: - Auto-Enable Launch at Login on First Trust

    private func enableLaunchAtLoginOnceIfNeeded() {
        guard LaunchAtLoginManager.isSupported else { return }
        guard !UserDefaults.standard.bool(forKey: Self.autoLoginConfiguredKey) else { return }
        UserDefaults.standard.set(true, forKey: Self.autoLoginConfiguredKey)
        if !LaunchAtLoginManager.isEnabled {
            _ = LaunchAtLoginManager.setEnabled(true)
        }
    }

    // MARK: - Minimal Guide Window Bindings

    private func setupGuideWindowBindings() {
        let vm = guideWindowController.viewModel
        vm.onRequestPermission = { [weak self] in
            self?.requestAccessibilityPermission()
        }
        vm.onToggleEnabled = { [weak self] enabled in
            self?.setEnabled(enabled)
        }
        vm.onToggleLaunchAtLogin = { [weak self] enabled in
            UserDefaults.standard.set(true, forKey: Self.autoLoginConfiguredKey)
            _ = LaunchAtLoginManager.setEnabled(enabled)
            self?.refreshUI()
        }
        vm.onDismiss = { [weak self] in
            guard let self else { return }
            if ScrollEventTap.isAccessibilityTrusted(prompt: false) {
                UserDefaults.standard.set(true, forKey: Self.onboardingCompletedKey)
            }
            self.guideWindowController.closeWindow()
        }
    }

    // MARK: - Ultra-Minimal 3-Item Menu Bar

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

        let vm = guideWindowController.viewModel
        vm.isTrusted = isTrusted
        vm.isEnabled = settings.isEnabled
        vm.isRunning = eventTap.isRunning
        vm.launchAtLoginSupported = LaunchAtLoginManager.isSupported
        vm.launchAtLogin = LaunchAtLoginManager.isEnabled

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
        permissionPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if ScrollEventTap.isAccessibilityTrusted(prompt: false) {
                    self.startEventTapIfPossible(promptForPermission: false)
                    self.enableLaunchAtLoginOnceIfNeeded()
                    self.refreshUI()
                    if self.guideWindowController.isVisible {
                        self.guideWindowController.showWindow()
                    }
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

        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(handleReopenNotification),
            name: Self.reopenNotificationName,
            object: nil
        )

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleSystemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
    }

    @objc private func handleReopenNotification() {
        refreshUI()
        guideWindowController.showWindow()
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

    // MARK: - Actions

    private func setEnabled(_ enabled: Bool) {
        settings.isEnabled = enabled
        settingsStore.save(settings)
        eventTap.updateSettings(settings)
        if settings.isEnabled && !eventTap.isRunning {
            startEventTapIfPossible(promptForPermission: false)
        }
        refreshUI()
    }

    @objc private func toggleEnabled() {
        setEnabled(!settings.isEnabled)
    }

    @objc private func toggleLaunchAtLogin() {
        UserDefaults.standard.set(true, forKey: Self.autoLoginConfiguredKey)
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
