import CoreGraphics
import Foundation
import XCTest
@testable import ScrollSplitCore

private struct StubSystemDirectionReader: SystemScrollDirectionReading {
    let isNatural: Bool
    func isSystemNaturalScrollingEnabled() -> Bool { isNatural }
}

final class ScrollSplitCoreTests: XCTestCase {
    // MARK: - Device Classification

    func testClassifiesDiscreteMouseWheel() {
        let kind = ScrollEventProcessor.classifyDevice(
            isContinuous: false,
            scrollPhase: 0,
            momentumPhase: 0
        )
        XCTAssertEqual(kind, .mouse)
    }

    func testClassifiesContinuousTrackpad() {
        let kind = ScrollEventProcessor.classifyDevice(
            isContinuous: true,
            scrollPhase: 0,
            momentumPhase: 0
        )
        XCTAssertEqual(kind, .trackpad)
    }

    func testClassifiesTrackpadByScrollPhaseEvenIfContinuousFlagZero() {
        let kind = ScrollEventProcessor.classifyDevice(
            isContinuous: false,
            scrollPhase: 1,
            momentumPhase: 0
        )
        XCTAssertEqual(kind, .trackpad)
    }

    func testClassifiesTrackpadByMomentumPhase() {
        let kind = ScrollEventProcessor.classifyDevice(
            isContinuous: false,
            scrollPhase: 0,
            momentumPhase: 2
        )
        XCTAssertEqual(kind, .trackpad)
    }

    // MARK: - Smart System-Aware Direction Decisions

    func testNormalDefaultsWithSystemNaturalOn() {
        let settings = ScrollSettings.standard
        let mouseSnap = ScrollEventSnapshot(isContinuous: false, deltaY: 3, pointDeltaY: 30, fixedPtDeltaY: 3.0)
        let trackpadSnap = ScrollEventSnapshot(isContinuous: true, deltaY: 2, pointDeltaY: 24, fixedPtDeltaY: 2.4)

        let mouseDecision = ScrollEventProcessor.decision(
            for: mouseSnap,
            settings: settings,
            systemNaturalScrolling: true
        )
        XCTAssertEqual(mouseDecision.deviceKind, .mouse)
        XCTAssertTrue(mouseDecision.invertVertical)
        XCTAssertTrue(mouseDecision.invertHorizontal)

        let trackpadDecision = ScrollEventProcessor.decision(
            for: trackpadSnap,
            settings: settings,
            systemNaturalScrolling: true
        )
        XCTAssertEqual(trackpadDecision.deviceKind, .trackpad)
        XCTAssertFalse(trackpadDecision.invertVertical)
        XCTAssertFalse(trackpadDecision.invertHorizontal)
    }

    func testNormalDefaultsAutoAdaptWhenSystemNaturalOff() {
        let settings = ScrollSettings.standard
        let mouseSnap = ScrollEventSnapshot(isContinuous: false, deltaY: 3)
        let trackpadSnap = ScrollEventSnapshot(isContinuous: true, deltaY: 2)

        // When macOS Natural Scrolling is OFF, mouse is already classic -> no invert;
        // trackpad is classic -> invert so trackpad stays natural!
        let mouseDecision = ScrollEventProcessor.decision(
            for: mouseSnap,
            settings: settings,
            systemNaturalScrolling: false
        )
        XCTAssertFalse(mouseDecision.invertVertical)
        XCTAssertFalse(mouseDecision.invertHorizontal)

        let trackpadDecision = ScrollEventProcessor.decision(
            for: trackpadSnap,
            settings: settings,
            systemNaturalScrolling: false
        )
        XCTAssertTrue(trackpadDecision.invertVertical)
        XCTAssertTrue(trackpadDecision.invertHorizontal)
    }

    func testDisabledSettingsNeverInvert() {
        var settings = ScrollSettings.standard
        settings.isEnabled = false

        let mouseSnap = ScrollEventSnapshot(isContinuous: false, deltaY: 5, deltaX: -2)
        let trackpadSnap = ScrollEventSnapshot(isContinuous: true, deltaY: 12, deltaX: 8)

        for systemNatural in [true, false] {
            let m = ScrollEventProcessor.decision(for: mouseSnap, settings: settings, systemNaturalScrolling: systemNatural)
            let t = ScrollEventProcessor.decision(for: trackpadSnap, settings: settings, systemNaturalScrolling: systemNatural)
            XCTAssertFalse(m.shouldModify)
            XCTAssertFalse(t.shouldModify)
        }
    }

    func testIndependentMouseVerticalAndHorizontalAxes() {
        let settings = ScrollSettings(
            isEnabled: true,
            trackpadDirection: .natural,
            mouseVerticalDirection: .classic,
            mouseHorizontalDirection: .natural
        )
        let mouseSnap = ScrollEventSnapshot(isContinuous: false, deltaY: 3, deltaX: -2)

        let decision = ScrollEventProcessor.decision(
            for: mouseSnap,
            settings: settings,
            systemNaturalScrolling: true
        )
        XCTAssertTrue(decision.invertVertical)
        XCTAssertFalse(decision.invertHorizontal)
    }

    // MARK: - Real CGEvent Mutation Fidelity

    func testRealMouseCGEventNegatesAllDeltaFieldsCleanly() throws {
        let event = try XCTUnwrap(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .line,
                wheelCount: 2,
                wheel1: 4,
                wheel2: -3,
                wheel3: 0
            )
        )

        let before = ScrollEventProcessor.snapshot(from: event)
        XCTAssertFalse(before.isContinuous)
        XCTAssertEqual(before.deltaY, 4)
        XCTAssertEqual(before.deltaX, -3)

        let diag = ScrollEventProcessor.process(
            cgEvent: event,
            settings: .standard,
            systemNaturalScrolling: true
        )

        XCTAssertEqual(diag.deviceKind, .mouse)
        XCTAssertTrue(diag.invertedVertical)
        XCTAssertTrue(diag.invertedHorizontal)
        XCTAssertEqual(diag.rawDeltaY, 4)
        XCTAssertEqual(diag.outputDeltaY, -4)
        XCTAssertEqual(diag.rawDeltaX, -3)
        XCTAssertEqual(diag.outputDeltaX, 3)

        let after = ScrollEventProcessor.snapshot(from: event)
        XCTAssertFalse(after.isContinuous)
        XCTAssertEqual(after.deltaY, -before.deltaY)
        XCTAssertEqual(after.pointDeltaY, -before.pointDeltaY)
        XCTAssertEqual(after.fixedPtDeltaY, -before.fixedPtDeltaY, accuracy: 0.0001)
        XCTAssertEqual(after.deltaX, -before.deltaX)
        XCTAssertEqual(after.pointDeltaX, -before.pointDeltaX)
        XCTAssertEqual(after.fixedPtDeltaX, -before.fixedPtDeltaX, accuracy: 0.0001)
    }

    func testRealTrackpadCGEventUntouchedWhenSystemNaturalOn() throws {
        let event = try XCTUnwrap(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 2,
                wheel1: 24,
                wheel2: -10,
                wheel3: 0
            )
        )

        let before = ScrollEventProcessor.snapshot(from: event)
        XCTAssertTrue(before.isContinuous)

        let diag = ScrollEventProcessor.process(
            cgEvent: event,
            settings: .standard,
            systemNaturalScrolling: true
        )

        XCTAssertEqual(diag.deviceKind, .trackpad)
        XCTAssertFalse(diag.wasInverted)

        let after = ScrollEventProcessor.snapshot(from: event)
        XCTAssertEqual(after, before)
    }

    func testRealTrackpadCGEventPreservesFractionalPrecisionWhenInverted() throws {
        let event = try XCTUnwrap(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 2,
                wheel1: 24,
                wheel2: -11,
                wheel3: 0
            )
        )

        let before = ScrollEventProcessor.snapshot(from: event)
        XCTAssertTrue(before.isContinuous)

        // With system Natural OFF, trackpad wants Natural -> must invert precisely.
        let diag = ScrollEventProcessor.process(
            cgEvent: event,
            settings: .standard,
            systemNaturalScrolling: false
        )

        XCTAssertEqual(diag.deviceKind, .trackpad)
        XCTAssertTrue(diag.invertedVertical)
        XCTAssertTrue(diag.invertedHorizontal)

        let after = ScrollEventProcessor.snapshot(from: event)
        XCTAssertTrue(after.isContinuous)
        XCTAssertEqual(after.deltaY, -before.deltaY)
        XCTAssertEqual(after.pointDeltaY, -before.pointDeltaY)
        XCTAssertEqual(after.fixedPtDeltaY, -before.fixedPtDeltaY, accuracy: 0.00001)
        XCTAssertEqual(after.deltaX, -before.deltaX)
        XCTAssertEqual(after.pointDeltaX, -before.pointDeltaX)
        XCTAssertEqual(after.fixedPtDeltaX, -before.fixedPtDeltaX, accuracy: 0.00001)
    }

    func testRealSlowMouseNotchWithZeroLineDeltaStillInvertsFractionalAndPointDeltas() throws {
        let event = try XCTUnwrap(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .line,
                wheelCount: 2,
                wheel1: 0,
                wheel2: 0,
                wheel3: 0
            )
        )
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: 0.1)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: 1)

        let diag = ScrollEventProcessor.process(
            cgEvent: event,
            settings: .standard,
            systemNaturalScrolling: true
        )

        XCTAssertEqual(diag.deviceKind, .mouse)
        XCTAssertTrue(diag.invertedVertical)
        XCTAssertEqual(diag.rawPointDeltaY, 1)
        XCTAssertEqual(diag.outputPointDeltaY, -1)
        XCTAssertEqual(event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1), -1)
        XCTAssertEqual(event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1), -0.1, accuracy: 0.001)
    }

    func testZeroDeltaSentinelEventIsNotMutated() throws {
        let event = try XCTUnwrap(
            CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 2,
                wheel1: 0,
                wheel2: 0,
                wheel3: 0
            )
        )

        let diag = ScrollEventProcessor.process(
            cgEvent: event,
            settings: .standard,
            systemNaturalScrolling: false
        )

        XCTAssertFalse(diag.invertedVertical)
        XCTAssertFalse(diag.invertedHorizontal)
        XCTAssertEqual(diag.outputDeltaY, 0)
        XCTAssertEqual(diag.outputDeltaX, 0)
    }

    // MARK: - Settings Persistence & EventTap State

    func testSettingsStoreRoundTripAndReset() {
        let suiteName = "com.scrollsplit.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = ScrollSettingsStore(userDefaults: defaults)
        XCTAssertEqual(store.load(), .standard)

        let custom = ScrollSettings(
            isEnabled: false,
            trackpadDirection: .classic,
            mouseVerticalDirection: .natural,
            mouseHorizontalDirection: .classic
        )
        store.save(custom)
        XCTAssertEqual(store.load(), custom)

        let reset = store.reset()
        XCTAssertEqual(reset, .standard)
        XCTAssertEqual(store.load(), .standard)
    }

    func testEventTapStateTracksSettingsAndSystemDirection() {
        let tap = ScrollEventTap(
            settings: .standard,
            systemDirectionReader: StubSystemDirectionReader(isNatural: false)
        )

        XCTAssertFalse(tap.isRunning)
        XCTAssertFalse(tap.isSystemNaturalScrolling)
        XCTAssertEqual(tap.currentSettings, .standard)

        var updated = ScrollSettings.standard
        updated.isEnabled = false
        tap.updateSettings(updated)
        XCTAssertEqual(tap.currentSettings.isEnabled, false)

        XCTAssertFalse(tap.refreshSystemNaturalScrolling())
    }
}
