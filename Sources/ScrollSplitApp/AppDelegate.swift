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
    private var menu = NSMenu()
    private var permissionPollTimer: Timer?
    private var testerWindowController: ScrollTesterWindowController?
    private var lastTapError: ScrollEventTapError?

    // Menu items refreshed dynamically
    private let statusHeaderItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let summaryHeaderItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let enableItem = NSMenuItem(title: L10n.enableMenuTitle, action: #selector(toggleEnabled), keyEquivalent: "e")
    private let permissionItem = NSMenuItem(title: L10n.grantPermissionMenuTitle, action: #selector(requestAccessibilityPermission), keyEquivalent: "")
    private let trackpadNaturalItem = NSMenuItem(title: L10n.trackpadNaturalMenuTitle, action: #selector(toggleTrackpadDirection), keyEquivalent: "")
    private let mouseVerticalClassicItem = NSMenuItem(title: L10n.mouseVerticalClassicMenuTitle, action: #selector(toggleMouseVerticalDirection), keyEquivalent: "")
    private let mouseHorizontalClassicItem = NSMenuItem(title: L10n.mouseHorizontalClassicMenuTitle, action: #selector(toggleMouseHorizontalDirection), keyEquivalent: "")
    private let testerItem = NSMenuItem(title: L10n.openTesterMenuTitle, action: #selector(openTesterWindow), keyEquivalent: "t")
    private let launchAtLoginItem = NSMenuItem(title: L10n.launchAtLoginMenuTitle, action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
    private let resetDefaultsItem = NSMenuItem(title: L10n.resetDefaultsMenuTitle, action: #selector(resetDefaults), keyEquivalent: "")
    private let systemDirectionInfoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let aboutItem = NSMenuItem(title: L10n.aboutMenuTitle, action: #selector(showAbout), keyEquivalent: "")
    private let quitItem = NSMenuItem(title: L10n.quitMenuTitle, action: #selector(quitApp), keyEquivalent: "q")

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ensureSingleInstance() else {
            NSApp.terminate(nil)
            return
        }

        settings = settingsStore.load()
        eventTap.updateSettings(settings)
        eventTap.setDiagnosticsHandler { [weak self] diagnostics in
            Task { @MainActor [weak self] in
                self?.testerWindowController?.recordGlobalEvent(diagnostics)
            }
        }

        setupMainMenu()
        setupStatusItem()
        observeSystemNotifications()

        let alreadyTrusted = ScrollEventTap.isAccessibilityTrusted(prompt: false)
        startEventTapIfPossible(promptForPermission: !alreadyTrusted)
        refreshUI()

        if !alreadyTrusted || CommandLine.arguments.contains("--open-tester") {
            openTesterWindow()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionPollTimer?.invalidate()
        testerWindowController?.cleanup()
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

    // MARK: - Status Item & Menu

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: L10n.quitMenuTitle, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem = item

        menu.delegate = self
        menu.autoenablesItems = false

        statusHeaderItem.isEnabled = false
        summaryHeaderItem.isEnabled = false
        systemDirectionInfoItem.isEnabled = false

        for actionItem in [
            enableItem,
            permissionItem,
            trackpadNaturalItem,
            mouseVerticalClassicItem,
            mouseHorizontalClassicItem,
            testerItem,
            launchAtLoginItem,
            resetDefaultsItem,
            aboutItem,
            quitItem
        ] {
            actionItem.target = self
        }

        menu.addItem(statusHeaderItem)
        menu.addItem(summaryHeaderItem)
        menu.addItem(.separator())
        menu.addItem(enableItem)
        menu.addItem(permissionItem)
        menu.addItem(.separator())
        menu.addItem(trackpadNaturalItem)
        menu.addItem(mouseVerticalClassicItem)
        menu.addItem(mouseHorizontalClassicItem)
        menu.addItem(.separator())
        menu.addItem(testerItem)
        menu.addItem(launchAtLoginItem)
        menu.addItem(resetDefaultsItem)
        menu.addItem(.separator())
        menu.addItem(systemDirectionInfoItem)
        menu.addItem(aboutItem)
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
        let isRunning = eventTap.isRunning
        let systemNatural = eventTap.isSystemNaturalScrolling

        if !isTrusted {
            statusHeaderItem.title = L10n.statusNeedsPermission
        } else if !settings.isEnabled {
            statusHeaderItem.title = L10n.statusPaused
        } else if isRunning {
            statusHeaderItem.title = L10n.statusRunning
        } else {
            statusHeaderItem.title = L10n.statusTapFailed
        }

        summaryHeaderItem.title = L10n.summaryLine(
            trackpad: settings.trackpadDirection,
            mouse: settings.mouseVerticalDirection
        )
        systemDirectionInfoItem.title = L10n.systemNaturalLine(systemNatural)

        enableItem.state = settings.isEnabled ? .on : .off
        permissionItem.isHidden = isTrusted

        trackpadNaturalItem.state = settings.trackpadDirection == .natural ? .on : .off
        mouseVerticalClassicItem.state = settings.mouseVerticalDirection == .classic ? .on : .off
        mouseHorizontalClassicItem.state = settings.mouseHorizontalDirection == .classic ? .on : .off

        launchAtLoginItem.isEnabled = LaunchAtLoginManager.isSupported
        launchAtLoginItem.state = LaunchAtLoginManager.isEnabled ? .on : .off

        updateStatusIcon(isTrusted: isTrusted, isActive: settings.isEnabled && isRunning)
        testerWindowController?.refreshState()
    }

    private func updateStatusIcon(isTrusted: Bool, isActive: Bool) {
        guard let button = statusItem?.button else { return }

        let symbolName: String
        if !isTrusted {
            symbolName = "exclamationmark.triangle"
        } else if isActive {
            symbolName = "computermouse.fill"
        } else {
            symbolName = "computermouse"
        }

        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: L10n.appName) {
            image.isTemplate = true
            button.image = image
            button.title = ""
            button.alphaValue = isActive || !isTrusted ? 1.0 : 0.5
        } else {
            button.title = "⇅"
        }

        button.toolTip = statusHeaderItem.title
    }

    // MARK: - Event Tap Lifecycle & Notifications

    private func startEventTapIfPossible(promptForPermission: Bool) {
        if promptForPermission {
            _ = ScrollEventTap.isAccessibilityTrusted(prompt: true)
        }

        do {
            try eventTap.start()
            lastTapError = nil
            stopPermissionPolling()
        } catch let error {
            lastTapError = error
            if error == .accessibilityPermissionRequired {
                startPermissionPolling()
            }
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

    private func commitSettings() {
        settingsStore.save(settings)
        eventTap.updateSettings(settings)
        if settings.isEnabled && !eventTap.isRunning {
            startEventTapIfPossible(promptForPermission: false)
        }
        refreshUI()
    }

    @objc private func toggleEnabled() {
        settings.isEnabled.toggle()
        commitSettings()
    }

    @objc private func toggleTrackpadDirection() {
        settings.trackpadDirection = settings.trackpadDirection.toggled
        commitSettings()
    }

    @objc private func toggleMouseVerticalDirection() {
        settings.mouseVerticalDirection = settings.mouseVerticalDirection.toggled
        commitSettings()
    }

    @objc private func toggleMouseHorizontalDirection() {
        settings.mouseHorizontalDirection = settings.mouseHorizontalDirection.toggled
        commitSettings()
    }

    @objc private func resetDefaults() {
        settings = settingsStore.reset()
        commitSettings()
    }

    @objc private func toggleLaunchAtLogin() {
        let next = !LaunchAtLoginManager.isEnabled
        _ = LaunchAtLoginManager.setEnabled(next)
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

    @objc private func openTesterWindow() {
        if testerWindowController == nil {
            let controller = ScrollTesterWindowController()
            controller.onOpenAccessibility = { [weak self] in
                self?.requestAccessibilityPermission()
            }
            controller.currentSettingsProvider = { [weak self] in
                guard let self else {
                    return (.standard, true, false, false)
                }
                return (
                    settings: self.settings,
                    systemNatural: self.eventTap.isSystemNaturalScrolling,
                    isTrusted: ScrollEventTap.isAccessibilityTrusted(prompt: false),
                    isRunning: self.eventTap.isRunning
                )
            }
            testerWindowController = controller
        }
        testerWindowController?.showAndRefresh()
    }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = L10n.appName
        alert.informativeText = L10n.aboutBody
        alert.alertStyle = .informational
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
