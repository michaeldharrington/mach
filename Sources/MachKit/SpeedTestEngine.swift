import Foundation
import os

/// Anything that can run a full speed test. Lets the view model be tested with a fake.
public protocol SpeedTester: Sendable {
    func run(onPhase: @Sendable @escaping (SpeedTestPhase) -> Void) async -> SpeedTestResult
}

public struct SpeedTestEngine: SpeedTester {
    private let transport: SpeedTestTransport
    private let config: SpeedTestConfig
    private let now: @Sendable () -> Date

    public init(transport: SpeedTestTransport,
                config: SpeedTestConfig = SpeedTestConfig(),
                now: @escaping @Sendable () -> Date = Date.init) {
        self.transport = transport
        self.config = config
        self.now = now
    }

    public func run(onPhase: @Sendable @escaping (SpeedTestPhase) -> Void = { _ in }) async -> SpeedTestResult {
        onPhase(.latency)
        let latency = await attempt("latency") {
            networkLatencyMs(samples: try await transport.pingSamples(count: config.pingCount))
        }
        if Task.isCancelled {
            onPhase(.finished)
            return SpeedTestResult(latencyMs: latency, timestamp: now())
        }

        onPhase(.download)
        let download = await attempt("download") {
            steadyStateMbps(
                samples: try await transport.downloadSamples(duration: config.testDuration,
                                                             parallel: config.parallel),
                warmup: config.warmup)
        }
        if Task.isCancelled {
            onPhase(.finished)
            return SpeedTestResult(downloadMbps: download, latencyMs: latency, timestamp: now())
        }

        onPhase(.upload)
        let upload = await attempt("upload") {
            steadyStateMbps(
                samples: try await transport.uploadSamples(duration: config.testDuration,
                                                           parallel: config.parallel),
                warmup: config.warmup)
        }

        onPhase(.finished)
        return SpeedTestResult(downloadMbps: download,
                               uploadMbps: upload,
                               latencyMs: latency,
                               timestamp: now())
    }

    private static let log = Logger(subsystem: "com.michaeldharrington.mach",
                                    category: "engine")

    /// Run a throwing producer; on any error (including cancellation) yield
    /// nil, so the phase renders as "—" rather than a made-up number.
    private func attempt(_ phase: StaticString, _ work: () async throws -> Double) async -> Double? {
        do {
            return try await work()
        } catch {
            Self.log.warning("\(phase, privacy: .public) phase failed: \(error, privacy: .public)")
            return nil
        }
    }
}
