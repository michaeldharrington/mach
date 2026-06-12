import Foundation

public protocol SettingsStore: AnyObject {
    var autoRefreshEnabled: Bool { get set }
    var autoRefreshMinutes: Int { get set }
    var lastResult: SpeedTestResult? { get set }
}

public final class UserDefaultsSettingsStore: SettingsStore {
    private let defaults: UserDefaults
    private enum Key {
        static let enabled = "autoRefreshEnabled"
        static let minutes = "autoRefreshMinutes"
        static let lastResult = "lastResult"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var autoRefreshEnabled: Bool {
        get { defaults.bool(forKey: Key.enabled) }
        set { defaults.set(newValue, forKey: Key.enabled) }
    }

    public var autoRefreshMinutes: Int {
        get {
            let stored = defaults.integer(forKey: Key.minutes)
            return stored == 0 ? 15 : stored   // 0 == unset -> default 15
        }
        set { defaults.set(newValue, forKey: Key.minutes) }
    }

    public var lastResult: SpeedTestResult? {
        get {
            guard let data = defaults.data(forKey: Key.lastResult) else { return nil }
            return try? JSONDecoder().decode(SpeedTestResult.self, from: data)
        }
        set {
            guard let value = newValue, let data = try? JSONEncoder().encode(value) else {
                defaults.removeObject(forKey: Key.lastResult)
                return
            }
            defaults.set(data, forKey: Key.lastResult)
        }
    }
}
