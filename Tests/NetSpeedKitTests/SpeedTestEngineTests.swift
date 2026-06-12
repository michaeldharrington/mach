import Testing
import Foundation
@testable import NetSpeedKit

private func makeConfig() -> SpeedTestConfig {
    // warmup 0 so the math in these tests measures from origin.
    SpeedTestConfig(pingCount: 1, testDuration: 1, warmup: 0, parallel: 1)
}

private let fixedDate = Date(timeIntervalSince1970: 1_000)

@Test func engineProducesAllMetricsOnSuccess() async {
    let transport = MockTransport(
        ping: .success([PingSample(rttSeconds: 0.020, serverMs: 5)]),       // 15 ms
        download: .success([ThroughputSample(cumulativeBytes: 0, elapsed: 0),
                            ThroughputSample(cumulativeBytes: 12_500_000, elapsed: 1)]), // 100
        upload: .success([ThroughputSample(cumulativeBytes: 0, elapsed: 0),
                          ThroughputSample(cumulativeBytes: 1_250_000, elapsed: 1)])     // 10
    )
    let engine = SpeedTestEngine(transport: transport, config: makeConfig(), now: { fixedDate })

    let result = await engine.run()

    #expect(result.latencyMs == 15)
    #expect(result.downloadMbps == 100)
    #expect(result.uploadMbps == 10)
    #expect(result.timestamp == fixedDate)
}

@Test func engineEmitsPhasesInOrder() async {
    let transport = MockTransport(
        ping: .success([PingSample(rttSeconds: 0.01, serverMs: nil)]),
        download: .success([ThroughputSample(cumulativeBytes: 0, elapsed: 0)]),
        upload: .success([ThroughputSample(cumulativeBytes: 0, elapsed: 0)])
    )
    let engine = SpeedTestEngine(transport: transport, config: makeConfig(), now: { fixedDate })

    let phases = LockedBox<[SpeedTestPhase]>([])
    _ = await engine.run { phase in phases.mutate { $0.append(phase) } }

    #expect(phases.value == [.latency, .download, .upload, .finished])
}

@Test func engineReturnsNilForFailedPhase() async {
    let transport = MockTransport(
        ping: .success([PingSample(rttSeconds: 0.02, serverMs: nil)]),  // 20 ms
        download: .failure(StubError()),
        upload: .success([ThroughputSample(cumulativeBytes: 0, elapsed: 0),
                          ThroughputSample(cumulativeBytes: 1_250_000, elapsed: 1)])
    )
    let engine = SpeedTestEngine(transport: transport, config: makeConfig(), now: { fixedDate })

    let result = await engine.run()

    #expect(result.downloadMbps == nil)
    #expect(result.latencyMs == 20)
    #expect(result.uploadMbps == 10)
}

/// Tiny thread-safe box so the @Sendable phase callback can record into it.
final class LockedBox<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var _value: T
    init(_ value: T) { _value = value }
    var value: T { lock.lock(); defer { lock.unlock() }; return _value }
    func mutate(_ f: (inout T) -> Void) { lock.lock(); f(&_value); lock.unlock() }
}
