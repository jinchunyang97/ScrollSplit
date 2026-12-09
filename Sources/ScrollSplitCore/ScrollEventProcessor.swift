import CoreGraphics
import Foundation

/// Immutable snapshot of the relevant fields of a macOS scroll wheel `CGEvent`.
public struct ScrollEventSnapshot: Sendable, Equatable {
    public let isContinuous: Bool
    public let scrollPhase: Int64
    public let momentumPhase: Int64

    public let deltaY: Int64
    public let pointDeltaY: Int64
    public let fixedPtDeltaY: Double

    public let deltaX: Int64
    public let pointDeltaX: Int64
    public let fixedPtDeltaX: Double

    public init(
        isContinuous: Bool,
        scrollPhase: Int64 = 0,
        momentumPhase: Int64 = 0,
        deltaY: Int64 = 0,
        pointDeltaY: Int64 = 0,
        fixedPtDeltaY: Double = 0,
        deltaX: Int64 = 0,
        pointDeltaX: Int64 = 0,
        fixedPtDeltaX: Double = 0
    ) {
        self.isContinuous = isContinuous
        self.scrollPhase = scrollPhase
        self.momentumPhase = momentumPhase
        self.deltaY = deltaY
        self.pointDeltaY = pointDeltaY
        self.fixedPtDeltaY = fixedPtDeltaY
        self.deltaX = deltaX
        self.pointDeltaX = pointDeltaX
        self.fixedPtDeltaX = fixedPtDeltaX
    }

    public var hasVerticalDelta: Bool {
        deltaY != 0 || pointDeltaY != 0 || fixedPtDeltaY != 0
    }

    public var hasHorizontalDelta: Bool {
        deltaX != 0 || pointDeltaX != 0 || fixedPtDeltaX != 0
    }
}

/// Inversion decision for a single scroll event.
public struct ScrollInversionDecision: Sendable, Equatable {
    public let deviceKind: ScrollDeviceKind
    public let invertVertical: Bool
    public let invertHorizontal: Bool

    public init(deviceKind: ScrollDeviceKind, invertVertical: Bool, invertHorizontal: Bool) {
        self.deviceKind = deviceKind
        self.invertVertical = invertVertical
        self.invertHorizontal = invertHorizontal
    }

    public var shouldModify: Bool {
        invertVertical || invertHorizontal
    }
}

/// Pure event classification, inversion decision logic, and safe CoreGraphics mutation.
public enum ScrollEventProcessor {
    /// Classifies whether a scroll event came from a continuous touch surface (trackpad)
    /// or a discrete physical mouse wheel.
    public static func classifyDevice(
        isContinuous: Bool,
        scrollPhase: Int64,
        momentumPhase: Int64
    ) -> ScrollDeviceKind {
        if isContinuous || scrollPhase != 0 || momentumPhase != 0 {
            return .trackpad
        }
        return .mouse
    }

    /// Computes whether vertical and/or horizontal scroll deltas should be inverted,
    /// taking macOS's current global "Natural scrolling" setting into account.
    public static func decision(
        for snapshot: ScrollEventSnapshot,
        settings: ScrollSettings,
        systemNaturalScrolling: Bool
    ) -> ScrollInversionDecision {
        let deviceKind = classifyDevice(
            isContinuous: snapshot.isContinuous,
            scrollPhase: snapshot.scrollPhase,
            momentumPhase: snapshot.momentumPhase
        )

        guard settings.isEnabled else {
            return ScrollInversionDecision(
                deviceKind: deviceKind,
                invertVertical: false,
                invertHorizontal: false
            )
        }

        let systemDirection: ScrollDirection = systemNaturalScrolling ? .natural : .classic

        switch deviceKind {
        case .trackpad:
            let shouldInvert = settings.trackpadDirection != systemDirection
            return ScrollInversionDecision(
                deviceKind: .trackpad,
                invertVertical: shouldInvert,
                invertHorizontal: shouldInvert
            )

        case .mouse:
            return ScrollInversionDecision(
                deviceKind: .mouse,
                invertVertical: settings.mouseVerticalDirection != systemDirection,
                invertHorizontal: settings.mouseHorizontalDirection != systemDirection
            )
        }
    }

    /// Extracts all scroll fields from a `CGEvent` before any in-place mutation.
    public static func snapshot(from event: CGEvent) -> ScrollEventSnapshot {
        ScrollEventSnapshot(
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
            scrollPhase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
            momentumPhase: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
            deltaY: event.getIntegerValueField(.scrollWheelEventDeltaAxis1),
            pointDeltaY: event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1),
            fixedPtDeltaY: event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1),
            deltaX: event.getIntegerValueField(.scrollWheelEventDeltaAxis2),
            pointDeltaX: event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2),
            fixedPtDeltaX: event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
        )
    }

    /// Processes and mutates a `CGEvent` in place according to `settings` and `systemNaturalScrolling`.
    ///
    /// CoreGraphics overwrites `pointDelta` and `fixedPtDelta` when `deltaAxis` is set.
    /// We therefore read all fields upfront, then write `deltaAxis`, `fixedPtDelta`, and `pointDelta`
    /// in that exact order so every consumer (AppKit, Electron, browsers, terminals, games) sees
    /// consistent negated values.
    @discardableResult
    public static func process(
        cgEvent event: CGEvent,
        settings: ScrollSettings,
        systemNaturalScrolling: Bool,
        now: Date = Date()
    ) -> ScrollEventDiagnostics {
        let snap = snapshot(from: event)
        let decision = decision(
            for: snap,
            settings: settings,
            systemNaturalScrolling: systemNaturalScrolling
        )

        let applyVertical = decision.invertVertical && snap.hasVerticalDelta
        let applyHorizontal = decision.invertHorizontal && snap.hasHorizontalDelta

        if applyVertical {
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: negate(snap.deltaY))
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: negate(snap.fixedPtDeltaY))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: negate(snap.pointDeltaY))
        }

        if applyHorizontal {
            event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: negate(snap.deltaX))
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: negate(snap.fixedPtDeltaX))
            event.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: negate(snap.pointDeltaX))
        }

        return ScrollEventDiagnostics(
            timestamp: now,
            deviceKind: decision.deviceKind,
            rawDeltaY: snap.deltaY,
            rawDeltaX: snap.deltaX,
            outputDeltaY: applyVertical ? negate(snap.deltaY) : snap.deltaY,
            outputDeltaX: applyHorizontal ? negate(snap.deltaX) : snap.deltaX,
            rawPointDeltaY: snap.pointDeltaY,
            rawPointDeltaX: snap.pointDeltaX,
            outputPointDeltaY: applyVertical ? negate(snap.pointDeltaY) : snap.pointDeltaY,
            outputPointDeltaX: applyHorizontal ? negate(snap.pointDeltaX) : snap.pointDeltaX,
            invertedVertical: applyVertical,
            invertedHorizontal: applyHorizontal
        )
    }

    private static func negate(_ value: Int64) -> Int64 {
        value == 0 ? 0 : (value == Int64.min ? Int64.max : -value)
    }

    private static func negate(_ value: Double) -> Double {
        value == 0 ? 0 : -value
    }
}
