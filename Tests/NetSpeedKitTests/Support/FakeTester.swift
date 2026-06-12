import Foundation
@testable import NetSpeedKit

struct FakeTester: SpeedTester {
    let result: SpeedTestResult
    func run(onPhase: @Sendable @escaping (SpeedTestPhase) -> Void) async -> SpeedTestResult {
        onPhase(.finished)
        return result
    }
}

final class InMemorySettingsStore: SettingsStore {
    var autoRefreshEnabled = false
    var autoRefreshMinutes = 15
    var lastResult: SpeedTestResult?
    init(lastResult: SpeedTestResult? = nil) { self.lastResult = lastResult }
}
