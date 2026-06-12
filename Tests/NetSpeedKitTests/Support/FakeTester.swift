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

/// A tester that suspends so a run can be cancelled while in flight.
/// Returns `cancelledResult` if its sleep is interrupted by cancellation,
/// otherwise `result`.
struct SlowFakeTester: SpeedTester {
    let result: SpeedTestResult
    let cancelledResult: SpeedTestResult
    func run(onPhase: @Sendable @escaping (SpeedTestPhase) -> Void) async -> SpeedTestResult {
        do {
            try await Task.sleep(for: .milliseconds(50))
        } catch {
            return cancelledResult
        }
        onPhase(.finished)
        return result
    }
}
