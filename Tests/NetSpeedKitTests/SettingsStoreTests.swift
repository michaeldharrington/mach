import Testing
import Foundation
@testable import NetSpeedKit

@Test func userDefaultsStoreRoundTripsSettings() throws {
    let suite = "netspeed.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let store = UserDefaultsSettingsStore(defaults: defaults)

    // Defaults when nothing stored yet.
    #expect(store.autoRefreshEnabled == false)
    #expect(store.autoRefreshMinutes == 15)
    #expect(store.lastResult == nil)

    store.autoRefreshEnabled = true
    store.autoRefreshMinutes = 30
    store.lastResult = SpeedTestResult(downloadMbps: 142, uploadMbps: 24,
                                       latencyMs: 11, timestamp: Date(timeIntervalSince1970: 5))

    // A fresh instance reads back the same values.
    let reopened = UserDefaultsSettingsStore(defaults: defaults)
    #expect(reopened.autoRefreshEnabled == true)
    #expect(reopened.autoRefreshMinutes == 30)
    #expect(reopened.lastResult?.downloadMbps == 142)
    #expect(reopened.lastResult?.timestamp == Date(timeIntervalSince1970: 5))
}
