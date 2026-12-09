import Foundation

/// Desired logical scrolling direction for an input device.
public enum ScrollDirection: String, Codable, Sendable, Equatable, CaseIterable {
    /// Content moves with fingers (macOS default for trackpads).
    case natural
    /// Traditional mouse wheel scrolling (rolling down scrolls page down).
    case classic

    public var toggled: ScrollDirection {
        switch self {
        case .natural: return .classic
        case .classic: return .natural
        }
    }
}

/// Classification of the physical input source for a scroll event.
public enum ScrollDeviceKind: String, Codable, Sendable, Equatable {
    /// Traditional discrete/stepped mouse wheel (USB, Bluetooth, 2.4 GHz).
    case mouse
    /// Continuous touch surface (MacBook Trackpad, Magic Trackpad, Magic Mouse touch).
    case trackpad
}

/// Diagnostic snapshot produced for each processed scroll wheel event.
public struct ScrollEventDiagnostics: Sendable, Equatable {
    public let timestamp: Date
    public let deviceKind: ScrollDeviceKind
    public let rawDeltaY: Int64
    public let rawDeltaX: Int64
    public let outputDeltaY: Int64
    public let outputDeltaX: Int64
    public let rawPointDeltaY: Int64
    public let rawPointDeltaX: Int64
    public let outputPointDeltaY: Int64
    public let outputPointDeltaX: Int64
    public let invertedVertical: Bool
    public let invertedHorizontal: Bool

    public init(
        timestamp: Date = Date(),
        deviceKind: ScrollDeviceKind,
        rawDeltaY: Int64,
        rawDeltaX: Int64,
        outputDeltaY: Int64,
        outputDeltaX: Int64,
        rawPointDeltaY: Int64,
        rawPointDeltaX: Int64,
        outputPointDeltaY: Int64,
        outputPointDeltaX: Int64,
        invertedVertical: Bool,
        invertedHorizontal: Bool
    ) {
        self.timestamp = timestamp
        self.deviceKind = deviceKind
        self.rawDeltaY = rawDeltaY
        self.rawDeltaX = rawDeltaX
        self.outputDeltaY = outputDeltaY
        self.outputDeltaX = outputDeltaX
        self.rawPointDeltaY = rawPointDeltaY
        self.rawPointDeltaX = rawPointDeltaX
        self.outputPointDeltaY = outputPointDeltaY
        self.outputPointDeltaX = outputPointDeltaX
        self.invertedVertical = invertedVertical
        self.invertedHorizontal = invertedHorizontal
    }

    public var wasInverted: Bool {
        invertedVertical || invertedHorizontal
    }
}
