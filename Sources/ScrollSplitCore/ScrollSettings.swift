import Foundation

/// User configuration for ScrollSplit.
///
/// Defaults reflect the most common macOS expectation:
/// - Trackpad uses natural scrolling
/// - Physical mouse wheel (vertical & horizontal) uses classic scrolling
public struct ScrollSettings: Codable, Sendable, Equatable {
    public var isEnabled: Bool
    public var trackpadDirection: ScrollDirection
    public var mouseVerticalDirection: ScrollDirection
    public var mouseHorizontalDirection: ScrollDirection

    public init(
        isEnabled: Bool = true,
        trackpadDirection: ScrollDirection = .natural,
        mouseVerticalDirection: ScrollDirection = .classic,
        mouseHorizontalDirection: ScrollDirection = .classic
    ) {
        self.isEnabled = isEnabled
        self.trackpadDirection = trackpadDirection
        self.mouseVerticalDirection = mouseVerticalDirection
        self.mouseHorizontalDirection = mouseHorizontalDirection
    }

    public static let standard = ScrollSettings()
}

/// Reads macOS's global "Natural scrolling" preference (`com.apple.swipescrolldirection`).
public protocol SystemScrollDirectionReading: Sendable {
    func isSystemNaturalScrollingEnabled() -> Bool
}

public struct MacOSSystemScrollDirectionReader: SystemScrollDirectionReading {
    private static let preferenceKey = "com.apple.swipescrolldirection"

    public init() {}

    public func isSystemNaturalScrollingEnabled() -> Bool {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        guard let value = CFPreferencesCopyAppValue(Self.preferenceKey as CFString, kCFPreferencesAnyApplication) else {
            // macOS enables Natural Scrolling by default when the key has never been written.
            return true
        }
        if let boolValue = value as? Bool {
            return boolValue
        }
        if let numberValue = value as? NSNumber {
            return numberValue.boolValue
        }
        return true
    }
}

/// Persists `ScrollSettings` in `UserDefaults`.
public final class ScrollSettingsStore {
    private static let storageKey = "com.scrollsplit.settings.v1"

    private let userDefaults: UserDefaults
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    public func load() -> ScrollSettings {
        guard let data = userDefaults.data(forKey: Self.storageKey),
              let decoded = try? decoder.decode(ScrollSettings.self, from: data) else {
            return .standard
        }
        return decoded
    }

    public func save(_ settings: ScrollSettings) {
        guard let data = try? encoder.encode(settings) else {
            return
        }
        userDefaults.set(data, forKey: Self.storageKey)
    }

    public func reset() -> ScrollSettings {
        userDefaults.removeObject(forKey: Self.storageKey)
        return .standard
    }
}
