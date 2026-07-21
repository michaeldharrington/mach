import Foundation

/// Steady-state throughput: ignore the slow-start warmup window, then measure
/// from the first post-warmup sample to the last sample.
public func steadyStateMbps(samples: [ThroughputSample], warmup: TimeInterval) -> Double {
    guard let last = samples.last else { return 0 }

    let anchor = samples.first(where: { $0.elapsed >= warmup }) ?? samples.first!
    let baseBytes: Int
    let baseElapsed: TimeInterval
    if anchor.elapsed >= last.elapsed {
        // Warmup swallowed everything (or single point) — measure from origin.
        baseBytes = 0
        baseElapsed = 0
    } else {
        baseBytes = anchor.cumulativeBytes
        baseElapsed = anchor.elapsed
    }
    return mbps(bytes: last.cumulativeBytes - baseBytes,
                seconds: last.elapsed - baseElapsed)
}

/// Median network latency in ms: per-sample (RTT − server processing), clamped at 0.
public func networkLatencyMs(samples: [PingSample]) -> Double {
    guard !samples.isEmpty else { return 0 }
    let values = samples
        .map { max(0, $0.rttSeconds * 1000 - ($0.serverMs ?? 0)) }
        .sorted()
    let mid = values.count / 2
    if values.count % 2 == 1 {
        return values[mid]
    } else {
        return (values[mid - 1] + values[mid]) / 2
    }
}
