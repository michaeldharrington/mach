import Foundation

/// Abstracts the network so the engine can be tested with a mock.
public protocol SpeedTestTransport: Sendable {
    func pingSamples(count: Int) async throws -> [PingSample]
    func downloadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample]
    func uploadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample]
}

/// Tunable parameters for a run.
public struct SpeedTestConfig: Sendable {
    public var pingCount: Int
    public var testDuration: TimeInterval
    public var warmup: TimeInterval
    public var parallel: Int

    public init(pingCount: Int = 5,
                testDuration: TimeInterval = 4,
                warmup: TimeInterval = 1,
                parallel: Int = 4) {
        self.pingCount = pingCount
        self.testDuration = testDuration
        self.warmup = warmup
        self.parallel = parallel
    }
}

/// Emitted as the engine moves through the test so the UI can show progress.
public enum SpeedTestPhase: Sendable, Equatable {
    case latency, download, upload, finished
}
