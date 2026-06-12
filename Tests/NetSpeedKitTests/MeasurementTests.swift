import Testing
import Foundation
@testable import NetSpeedKit

@Test func mbpsConvertsBytesPerSecond() {
    // 12.5 MB in 1 s == 100 Mbps (12_500_000 * 8 / 1e6)
    #expect(mbps(bytes: 12_500_000, seconds: 1) == 100)
    #expect(mbps(bytes: 1_000_000, seconds: 1) == 8)
}

@Test func mbpsIsZeroForNonPositiveTime() {
    #expect(mbps(bytes: 1_000_000, seconds: 0) == 0)
    #expect(mbps(bytes: 1_000_000, seconds: -1) == 0)
}

@Test func steadyStateDiscardsWarmupWindow() {
    // Anchor at first sample with elapsed >= warmup (1s), measure to the last.
    let samples = [
        ThroughputSample(cumulativeBytes: 0,          elapsed: 0),
        ThroughputSample(cumulativeBytes: 1_000_000,  elapsed: 1),
        ThroughputSample(cumulativeBytes: 13_500_000, elapsed: 2),
    ]
    // (13_500_000 - 1_000_000) bytes over (2 - 1) s == 100 Mbps
    #expect(steadyStateMbps(samples: samples, warmup: 1) == 100)
}

@Test func steadyStateFallsBackToOriginWhenWarmupExceedsData() {
    let samples = [
        ThroughputSample(cumulativeBytes: 0,          elapsed: 0),
        ThroughputSample(cumulativeBytes: 50_000_000, elapsed: 0.5),
    ]
    // No sample reaches warmup=1s, so measure from origin: 50MB / 0.5s == 800 Mbps
    #expect(steadyStateMbps(samples: samples, warmup: 1) == 800)
}

@Test func steadyStateIsZeroForEmptyOrSinglePoint() {
    #expect(steadyStateMbps(samples: [], warmup: 1) == 0)
    #expect(steadyStateMbps(samples: [ThroughputSample(cumulativeBytes: 0, elapsed: 0)],
                            warmup: 1) == 0)
}

@Test func latencySubtractsServerTimeAndTakesMedian() {
    let samples = [
        PingSample(rttSeconds: 0.030, serverMs: 10),  // 20 ms network
        PingSample(rttSeconds: 0.050, serverMs: 10),  // 40 ms network
        PingSample(rttSeconds: 0.040, serverMs: 10),  // 30 ms network
    ]
    #expect(networkLatencyMs(samples: samples) == 30)  // median of 20,30,40
}

@Test func latencyUsesFullRttWhenNoServerTime() {
    let samples = [PingSample(rttSeconds: 0.025, serverMs: nil)]
    #expect(networkLatencyMs(samples: samples) == 25)
}

@Test func latencyClampsNegativeToZeroAndAveragesEvenMedian() {
    let samples = [
        PingSample(rttSeconds: 0.005, serverMs: 10),  // -5 -> clamped to 0
        PingSample(rttSeconds: 0.020, serverMs: 0),   // 20
    ]
    #expect(networkLatencyMs(samples: samples) == 10)  // (0 + 20) / 2
}

@Test func latencyIsZeroForEmpty() {
    #expect(networkLatencyMs(samples: []) == 0)
}
