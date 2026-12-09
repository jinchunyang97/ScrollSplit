import AppKit
import CoreGraphics
import ScrollSplitCore

/// Interactive live tester window for verifying Mouse vs. Trackpad scrolling and inspecting events.
@MainActor
final class ScrollTesterWindowController: NSWindowController {
    private let statusLabel = NSTextField(labelWithString: "")
    private let configLabel = NSTextField(labelWithString: "")
    private let permissionBanner = NSView()
    private let permissionLabel = NSTextField(wrappingLabelWithString: L10n.permissionBannerText)
    private let openPermissionButton = NSButton(title: L10n.openAccessibilityButton, target: nil, action: nil)
    private let selfCheckButton = NSButton(title: L10n.runSelfCheckButton, target: nil, action: nil)
    private let lastEventLabel = NSTextField(wrappingLabelWithString: L10n.waitingForScrollEvent)
    private let eventLogView = NSTextView()
    private let playgroundScrollView = NSScrollView()

    private var eventLines: [String] = []
    private var localScrollMonitor: Any?

    var onOpenAccessibility: (() -> Void)?
    var currentSettingsProvider: (() -> (settings: ScrollSettings, systemNatural: Bool, isTrusted: Bool, isRunning: Bool))?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 520),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.testerWindowTitle
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
        setupUI()
        installLocalScrollMonitor()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func cleanup() {
        if let monitor = localScrollMonitor {
            NSEvent.removeMonitor(monitor)
            localScrollMonitor = nil
        }
    }

    func showAndRefresh() {
        refreshState()
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refreshState() {
        guard let state = currentSettingsProvider?() else { return }

        if !state.isTrusted {
            statusLabel.stringValue = L10n.statusNeedsPermission
            statusLabel.textColor = .systemOrange
        } else if !state.settings.isEnabled {
            statusLabel.stringValue = L10n.statusPaused
            statusLabel.textColor = .secondaryLabelColor
        } else if state.isRunning {
            statusLabel.stringValue = L10n.statusRunning
            statusLabel.textColor = .systemGreen
        } else {
            statusLabel.stringValue = L10n.statusTapFailed
            statusLabel.textColor = .systemRed
        }

        let summary = L10n.summaryLine(
            trackpad: state.settings.trackpadDirection,
            mouse: state.settings.mouseVerticalDirection
        )
        let systemText = L10n.systemNaturalLine(state.systemNatural)
        configLabel.stringValue = "\(summary)  ·  \(systemText)"
        permissionBanner.isHidden = state.isTrusted
    }

    func recordGlobalEvent(_ diagnostics: ScrollEventDiagnostics) {
        let timeString = Self.timeFormatter.string(from: diagnostics.timestamp)
        let device = L10n.deviceName(diagnostics.deviceKind)
        let action: String
        if diagnostics.wasInverted {
            action = L10n.isChinese ? "已反转" : "Inverted"
        } else {
            action = L10n.isChinese ? "保持原向" : "Pass-through"
        }

        let summary = "[\(timeString)] \(device) | Y:\(diagnostics.rawDeltaY)(\(diagnostics.rawPointDeltaY)px)→\(diagnostics.outputDeltaY)(\(diagnostics.outputPointDeltaY)px), X:\(diagnostics.rawDeltaX)→\(diagnostics.outputDeltaX) | \(action)"
        appendLogLine(summary)
    }

    private func appendLogLine(_ line: String) {
        lastEventLabel.stringValue = line
        eventLines.insert(line, at: 0)
        if eventLines.count > 25 {
            eventLines.removeLast(eventLines.count - 25)
        }
        eventLogView.string = eventLines.joined(separator: "\n")
    }

    private func installLocalScrollMonitor() {
        localScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = self.window, window.isVisible else {
                return event
            }
            // Only log local AppKit scroll events when the global event tap isn't active
            // (so we don't duplicate entries when Accessibility permission is granted).
            if let state = self.currentSettingsProvider?(), state.isRunning {
                return event
            }
            let kind: ScrollDeviceKind = (event.hasPreciseScrollingDeltas || event.phase != [] || event.momentumPhase != [])
                ? .trackpad
                : .mouse
            let timeString = Self.timeFormatter.string(from: Date())
            let device = L10n.deviceName(kind)
            let suffix = L10n.isChinese ? "（仅本地预览，未拦截）" : "(local preview, tap inactive)"
            let line = "[\(timeString)] \(device) | ΔY:\(String(format: "%.1f", event.scrollingDeltaY)), ΔX:\(String(format: "%.1f", event.scrollingDeltaX)) \(suffix)"
            self.appendLogLine(line)
            return event
        }
    }

    @objc private func handleOpenAccessibility() {
        onOpenAccessibility?()
    }

    @objc private func handleRunSelfCheck() {
        let result = runCorePipelineSelfCheck()
        let line = L10n.selfCheckResult(passed: result.passed, details: result.details)
        appendLogLine(line)
    }

    private func runCorePipelineSelfCheck() -> (passed: Bool, details: String) {
        let settings = ScrollSettings.standard

        guard let mouseEvent = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .line,
            wheelCount: 2,
            wheel1: 3,
            wheel2: -2,
            wheel3: 0
        ),
        let trackpadEvent = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: 24,
            wheel2: -10,
            wheel3: 0
        ) else {
            return (false, "CGEvent allocation failed")
        }

        // With macOS Natural Scrolling ON: mouse should invert, trackpad should remain untouched.
        let mouseDiag = ScrollEventProcessor.process(
            cgEvent: mouseEvent,
            settings: settings,
            systemNaturalScrolling: true
        )
        let trackpadDiag = ScrollEventProcessor.process(
            cgEvent: trackpadEvent,
            settings: settings,
            systemNaturalScrolling: true
        )

        let mouseOk = mouseDiag.deviceKind == .mouse
            && mouseDiag.invertedVertical
            && mouseDiag.invertedHorizontal
            && mouseEvent.getIntegerValueField(.scrollWheelEventDeltaAxis1) == -3
            && mouseEvent.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == -30
            && mouseEvent.getIntegerValueField(.scrollWheelEventDeltaAxis2) == 2

        let trackpadOk = trackpadDiag.deviceKind == .trackpad
            && !trackpadDiag.invertedVertical
            && !trackpadDiag.invertedHorizontal
            && trackpadEvent.getIntegerValueField(.scrollWheelEventPointDeltaAxis1) == 24

        let passed = mouseOk && trackpadOk
        let details = L10n.isChinese
            ? "鼠标(3→\(mouseEvent.getIntegerValueField(.scrollWheelEventDeltaAxis1))), 触控板(24px→\(trackpadEvent.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))px)"
            : "Mouse(3→\(mouseEvent.getIntegerValueField(.scrollWheelEventDeltaAxis1))), Trackpad(24px→\(trackpadEvent.getIntegerValueField(.scrollWheelEventPointDeltaAxis1))px)"
        return (passed, details)
    }

    private func setupUI() {
        guard let contentView = window?.contentView else { return }

        let rootStack = NSStackView()
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = 12
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            rootStack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            rootStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            rootStack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16)
        ])

        statusLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        configLabel.font = .systemFont(ofSize: 12)
        configLabel.textColor = .secondaryLabelColor

        let subtitleLabel = NSTextField(wrappingLabelWithString: L10n.testerSubtitle)
        subtitleLabel.font = .systemFont(ofSize: 12)
        subtitleLabel.textColor = .secondaryLabelColor

        // Permission banner
        permissionBanner.wantsLayer = true
        permissionBanner.layer?.cornerRadius = 8
        permissionBanner.layer?.backgroundColor = NSColor.systemOrange.withAlphaComponent(0.14).cgColor
        permissionBanner.translatesAutoresizingMaskIntoConstraints = false

        permissionLabel.font = .systemFont(ofSize: 12)
        permissionLabel.translatesAutoresizingMaskIntoConstraints = false

        openPermissionButton.target = self
        openPermissionButton.action = #selector(handleOpenAccessibility)
        openPermissionButton.bezelStyle = .rounded
        openPermissionButton.translatesAutoresizingMaskIntoConstraints = false

        permissionBanner.addSubview(permissionLabel)
        permissionBanner.addSubview(openPermissionButton)
        NSLayoutConstraint.activate([
            permissionLabel.topAnchor.constraint(equalTo: permissionBanner.topAnchor, constant: 10),
            permissionLabel.leadingAnchor.constraint(equalTo: permissionBanner.leadingAnchor, constant: 12),
            permissionLabel.trailingAnchor.constraint(equalTo: permissionBanner.trailingAnchor, constant: -12),
            openPermissionButton.topAnchor.constraint(equalTo: permissionLabel.bottomAnchor, constant: 8),
            openPermissionButton.leadingAnchor.constraint(equalTo: permissionBanner.leadingAnchor, constant: 12),
            openPermissionButton.bottomAnchor.constraint(equalTo: permissionBanner.bottomAnchor, constant: -10)
        ])

        // Controls row
        selfCheckButton.target = self
        selfCheckButton.action = #selector(handleRunSelfCheck)
        selfCheckButton.bezelStyle = .rounded

        lastEventLabel.font = .monospacedSystemFont(ofSize: 11.5, weight: .medium)
        lastEventLabel.textColor = .labelColor

        // Scrollable test playground (40 rows)
        playgroundScrollView.hasVerticalScroller = true
        playgroundScrollView.hasHorizontalScroller = true
        playgroundScrollView.borderType = .bezelBorder
        playgroundScrollView.translatesAutoresizingMaskIntoConstraints = false

        let docView = FlippedDocumentView(frame: NSRect(x: 0, y: 0, width: 760, height: 1280))
        for row in 1...40 {
            let rowBox = NSTextField(labelWithString: L10n.isChinese
                ? "测试行 \(String(format: "%02d", row)) — 向下滚鼠标滚轮应看到更大编号；触控板双指上推应看到更大编号（← 可横向滚动测试 →）"
                : "Test Row \(String(format: "%02d", row)) — Roll mouse wheel down to move to higher numbers; swipe trackpad up naturally (← horizontal test →)")
            rowBox.font = .monospacedSystemFont(ofSize: 12, weight: row % 5 == 0 ? .semibold : .regular)
            rowBox.textColor = row % 5 == 0 ? .controlAccentColor : .labelColor
            rowBox.frame = NSRect(x: 12, y: (row - 1) * 32 + 6, width: 730, height: 22)
            docView.addSubview(rowBox)
        }
        playgroundScrollView.documentView = docView

        // Event log console
        let logScrollView = NSScrollView()
        logScrollView.hasVerticalScroller = true
        logScrollView.borderType = .bezelBorder
        logScrollView.translatesAutoresizingMaskIntoConstraints = false

        eventLogView.isEditable = false
        eventLogView.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        eventLogView.textContainerInset = NSSize(width: 6, height: 6)
        eventLogView.autoresizingMask = [.width]
        logScrollView.documentView = eventLogView

        rootStack.addArrangedSubview(statusLabel)
        rootStack.addArrangedSubview(configLabel)
        rootStack.addArrangedSubview(subtitleLabel)
        rootStack.addArrangedSubview(permissionBanner)
        rootStack.addArrangedSubview(selfCheckButton)
        rootStack.addArrangedSubview(lastEventLabel)
        rootStack.addArrangedSubview(playgroundScrollView)
        rootStack.addArrangedSubview(logScrollView)

        NSLayoutConstraint.activate([
            permissionBanner.widthAnchor.constraint(equalTo: rootStack.widthAnchor),
            playgroundScrollView.widthAnchor.constraint(equalTo: rootStack.widthAnchor),
            playgroundScrollView.heightAnchor.constraint(equalToConstant: 180),
            logScrollView.widthAnchor.constraint(equalTo: rootStack.widthAnchor),
            logScrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100)
        ])
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()
}

private final class FlippedDocumentView: NSView {
    override var isFlipped: Bool { true }
}
