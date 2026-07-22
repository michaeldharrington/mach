import Foundation

/// Measures against Cloudflare's public speed-test endpoints.
public struct CloudflareTransport: SpeedTestTransport {
    private let session: URLSession
    private static let base = "https://speed.cloudflare.com"
    private static let chunkBytes = 25_000_000   // 25 MB per request

    /// URLSession configuration used by default: caps each request at 10s so a
    /// stalled connection can't hang a test phase for the system default (60s).
    public static var defaultConfiguration: URLSessionConfiguration {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        return config
    }

    public init(session: URLSession = URLSession(configuration: CloudflareTransport.defaultConfiguration)) {
        self.session = session
    }

    public func pingSamples(count: Int) async throws -> [PingSample] {
        var samples: [PingSample] = []
        let url = URL(string: "\(Self.base)/__down?bytes=0")!
        let clock = ContinuousClock()
        for _ in 0..<count {
            let start = clock.now
            let (_, response) = try await session.data(from: url)
            let elapsed = clock.now - start
            let rtt = Double(elapsed.components.seconds)
                    + Double(elapsed.components.attoseconds) / 1e18
            samples.append(PingSample(rttSeconds: rtt,
                                      serverMs: Self.serverTimingMs(response)))
        }
        return samples
    }

    public func downloadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        let url = URL(string: "\(Self.base)/__down?bytes=\(Self.chunkBytes)")!
        return try await measure(duration: duration, parallel: parallel) {
            let (data, _) = try await session.data(from: url)
            return data.count
        }
    }

    public func uploadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        let url = URL(string: "\(Self.base)/__up")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        let request = req
        let payload = Data(count: Self.chunkBytes)
        return try await measure(duration: duration, parallel: parallel) {
            _ = try await session.upload(for: request, from: payload)
            return payload.count
        }
    }

    /// Run `transfer` repeatedly across `parallel` tasks until `duration` elapses,
    /// recording a cumulative-bytes/elapsed sample after each completed transfer.
    private func measure(duration: TimeInterval,
                         parallel: Int,
                         transfer: @escaping @Sendable () async throws -> Int) async throws -> [ThroughputSample] {
        let accumulator = ByteAccumulator()
        let clock = ContinuousClock()
        let start = clock.now
        let deadline = start.advanced(by: .seconds(duration))

        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<parallel {
                group.addTask {
                    while clock.now < deadline {
                        let bytes = try await transfer()
                        let d = clock.now - start
                        let elapsed = Double(d.components.seconds)
                                    + Double(d.components.attoseconds) / 1e18
                        await accumulator.add(bytes: bytes, at: elapsed)
                    }
                }
            }
            try await group.waitForAll()
        }
        return await accumulator.samples()
    }

    private static func serverTimingMs(_ response: URLResponse?) -> Double? {
        guard let http = response as? HTTPURLResponse,
              let header = http.value(forHTTPHeaderField: "Server-Timing") else { return nil }
        // Example: "cfRequestDuration;dur=12.3"
        for part in header.split(separator: ",") {
            let fields = part.split(separator: ";")
            guard fields.first?.trimmingCharacters(in: .whitespaces) == "cfRequestDuration" else { continue }
            for f in fields where f.contains("dur=") {
                if let v = f.split(separator: "=").last, let ms = Double(v) { return ms }
            }
        }
        return nil
    }
}

/// Serializes cumulative byte/elapsed readings across concurrent transfers.
private actor ByteAccumulator {
    private var total = 0
    private var collected: [ThroughputSample] = []

    func add(bytes: Int, at elapsed: TimeInterval) {
        total += bytes
        collected.append(ThroughputSample(cumulativeBytes: total, elapsed: elapsed))
    }

    func samples() -> [ThroughputSample] {
        // Prepend an origin so steadyStateMbps has a clean baseline.
        [ThroughputSample(cumulativeBytes: 0, elapsed: 0)]
            + collected.sorted { $0.elapsed < $1.elapsed }
    }
}
