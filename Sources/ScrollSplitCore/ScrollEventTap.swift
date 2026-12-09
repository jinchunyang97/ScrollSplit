import ApplicationServices
import CoreGraphics
import Foundation
import os

/// Errors returned when starting the global scroll event tap.
public enum ScrollEventTapError: Error, Sendable, Equatable {
    case accessibilityPermissionRequired
    case tapCreationFailed
}

/// Manages a session-level `CGEventTap` that intercepts scroll wheel events and adjusts
/// mouse vs. trackpad scroll direction independently.
public final class ScrollEventTap: @unchecked Sendable {
    private struct RuntimeState: Sendable {
        var settings: ScrollSettings
        var systemNaturalScrolling: Bool
        var isActive: Bool = false
        var onDiagnostics: (@Sendable (ScrollEventDiagnostics) -> Void)?
    }

    private let state: OSAllocatedUnfairLock<RuntimeState>
    private let systemDirectionReader: any SystemScrollDirectionReading

    private var machPort: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var attachedRunLoop: CFRunLoop?

    public init(
        settings: ScrollSettings = .standard,
        systemDirectionReader: any SystemScrollDirectionReading = MacOSSystemScrollDirectionReader()
    ) {
        self.systemDirectionReader = systemDirectionReader
        let initialNatural = systemDirectionReader.isSystemNaturalScrollingEnabled()
        self.state = OSAllocatedUnfairLock(
            initialState: RuntimeState(
                settings: settings,
                systemNaturalScrolling: initialNatural
            )
        )
    }

    deinit {
        stop()
    }

    /// Returns whether the current process has macOS Accessibility trust.
    /// Pass `prompt: true` to display the system prompt guiding the user to System Settings.
    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        if prompt {
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        return AXIsProcessTrusted()
    }

    public var isRunning: Bool {
        state.withLock { $0.isActive }
    }

    public var currentSettings: ScrollSettings {
        state.withLock { $0.settings }
    }

    public var isSystemNaturalScrolling: Bool {
        state.withLock { $0.systemNaturalScrolling }
    }

    public func updateSettings(_ newSettings: ScrollSettings) {
        state.withLock { $0.settings = newSettings }
    }

    @discardableResult
    public func refreshSystemNaturalScrolling() -> Bool {
        let updated = systemDirectionReader.isSystemNaturalScrollingEnabled()
        state.withLock { $0.systemNaturalScrolling = updated }
        return updated
    }

    public func setDiagnosticsHandler(_ handler: (@Sendable (ScrollEventDiagnostics) -> Void)?) {
        state.withLock { $0.onDiagnostics = handler }
    }

    /// Starts intercepting `scrollWheel` events on the given run loop (defaults to main run loop).
    public func start(on runLoop: CFRunLoop = CFRunLoopGetMain()) throws(ScrollEventTapError) {
        if isRunning, machPort != nil {
            refreshSystemNaturalScrolling()
            ensureEnabled()
            return
        }

        guard Self.isAccessibilityTrusted(prompt: false) else {
            throw .accessibilityPermissionRequired
        }

        refreshSystemNaturalScrolling()

        let mask = CGEventMask(1) << CGEventType.scrollWheel.rawValue
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: Self.eventTapCallback,
            userInfo: userInfo
        ) ?? CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: Self.eventTapCallback,
            userInfo: userInfo
        ) else {
            throw .tapCreationFailed
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
            CFMachPortInvalidate(port)
            throw .tapCreationFailed
        }

        CFRunLoopAddSource(runLoop, source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)

        self.machPort = port
        self.runLoopSource = source
        self.attachedRunLoop = runLoop
        self.state.withLock { $0.isActive = true }
    }

    /// Stops intercepting scroll events and releases CoreGraphics resources.
    public func stop() {
        state.withLock { $0.isActive = false }

        if let port = machPort {
            CGEvent.tapEnable(tap: port, enable: false)
        }
        if let source = runLoopSource, let runLoop = attachedRunLoop {
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
        }
        if let port = machPort {
            CFMachPortInvalidate(port)
        }

        runLoopSource = nil
        machPort = nil
        attachedRunLoop = nil
    }

    /// Re-enables the underlying `CGEventTap` if macOS disabled it (e.g., after sleep or timeout).
    public func ensureEnabled() {
        guard let port = machPort, state.withLock({ $0.isActive }) else {
            return
        }
        if !CGEvent.tapIsEnabled(tap: port) {
            CGEvent.tapEnable(tap: port, enable: true)
        }
    }

    private func handleScrollEvent(_ event: CGEvent) {
        let snapshotState = state.withLock { ($0.settings, $0.systemNaturalScrolling, $0.onDiagnostics) }
        let diagnostics = ScrollEventProcessor.process(
            cgEvent: event,
            settings: snapshotState.0,
            systemNaturalScrolling: snapshotState.1
        )
        snapshotState.2?(diagnostics)
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }

        let tap = Unmanaged<ScrollEventTap>.fromOpaque(userInfo).takeUnretainedValue()

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            tap.ensureEnabled()
            return Unmanaged.passUnretained(event)
        }

        if type == .scrollWheel {
            tap.handleScrollEvent(event)
        }

        return Unmanaged.passUnretained(event)
    }
}
