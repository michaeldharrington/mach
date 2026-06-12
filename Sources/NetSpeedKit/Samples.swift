import Foundation

/// A point-in-time reading of total bytes transferred since a test phase began.
public struct ThroughputSample: Sendable, Equatable {
    public let cumulativeBytes: Int
    public let elapsed: TimeInterval   // seconds since phase start
    public init(cumulativeBytes: Int, elapsed: TimeInterval) {
        self.cumulativeBytes = cumulativeBytes
        self.elapsed = elapsed
    }
}

/// One latency probe: round-trip time and Cloudflare's reported server processing time.
public struct PingSample: Sendable, Equatable {
    public let rttSeconds: Double
    public let serverMs: Double?       // cfRequestDuration, if present
    public init(rttSeconds: Double, serverMs: Double?) {
        self.rttSeconds = rttSeconds
        self.serverMs = serverMs
    }
}

/// Convert a byte count over a duration into megabits per second.
public func mbps(bytes: Int, seconds: TimeInterval) -> Double {
    guard seconds > 0 else { return 0 }
    return Double(bytes) * 8 / seconds / 1_000_000
}
