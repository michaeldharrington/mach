import Testing
import Foundation
@testable import MachKit

private let networkEnabled = ProcessInfo.processInfo.environment["NETSPEED_NETWORK_TESTS"] != nil

@Test
func defaultConfigurationCapsRequestTimeout() {
    let config = CloudflareTransport.defaultConfiguration
    #expect(config.timeoutIntervalForRequest == 10)
}

/// Serialized: StubURLProtocol's handler is process-global.
@Suite(.serialized)
struct TransportResponseValidation {
    /// Cloudflare's rate-limit body — 16 bytes that must never be counted as
    /// a throughput measurement.
    private static let rateLimitBody = Data("error code: 1015".utf8)

    @Test func downloadThrowsOnNon200Response() async throws {
        StubURLProtocol.handler = { _ in (429, Self.rateLimitBody) }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        await #expect(throws: (any Error).self) {
            _ = try await transport.downloadSamples(duration: 0.5, parallel: 2)
        }
    }

    @Test func uploadThrowsOnNon200Response() async throws {
        StubURLProtocol.handler = { _ in (429, Self.rateLimitBody) }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        await #expect(throws: (any Error).self) {
            _ = try await transport.uploadSamples(duration: 0.5, parallel: 2)
        }
    }

    @Test func pingThrowsOnNon200Response() async throws {
        StubURLProtocol.handler = { _ in (530, Data()) }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        await #expect(throws: (any Error).self) {
            _ = try await transport.pingSamples(count: 2)
        }
    }

    @Test func downloadThrowsWhenNoTransferCompletes() async throws {
        // duration 0: every worker sees the deadline already passed and
        // records nothing. That must surface as a failure ("—"), not 0 Mbps.
        StubURLProtocol.handler = { _ in (200, Data(count: 1000)) }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        await #expect(throws: (any Error).self) {
            _ = try await transport.downloadSamples(duration: 0, parallel: 2)
        }
    }

    @Test func downloadKeepsCompletedSamplesWhenRateLimitedMidPhase() async throws {
        // Cloudflare's limiter can trip partway through a phase; the chunks
        // that completed before it are still a valid measurement.
        let served = LockedBox(0)
        StubURLProtocol.handler = { _ in
            served.mutate { $0 += 1 }
            return served.value <= 4 ? (200, Data(count: 500_000))
                                     : (429, Data("0".utf8))
        }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        let samples = try await transport.downloadSamples(duration: 0.5, parallel: 2)
        #expect(samples.last!.cumulativeBytes == 4 * 500_000)
    }

    @Test func downloadMeasuresSuccessfulResponses() async throws {
        StubURLProtocol.handler = { _ in (200, Data(count: 500_000)) }
        let transport = CloudflareTransport(session: StubURLProtocol.makeSession())
        let samples = try await transport.downloadSamples(duration: 0.3, parallel: 2)
        #expect(samples.last!.cumulativeBytes >= 500_000)
        #expect(steadyStateMbps(samples: samples, warmup: 0) > 0)
    }
}

@Test(.enabled(if: networkEnabled))
func cloudflareReturnsPlausibleDownload() async throws {
    let transport = CloudflareTransport()
    let samples = try await transport.downloadSamples(duration: 3, parallel: 4)
    let speed = steadyStateMbps(samples: samples, warmup: 1)
    #expect(samples.count > 1)
    #expect(speed > 0)
}

@Test(.enabled(if: networkEnabled))
func cloudflareReturnsPlausibleLatency() async throws {
    let transport = CloudflareTransport()
    let ms = networkLatencyMs(samples: try await transport.pingSamples(count: 5))
    #expect(ms > 0)
    #expect(ms < 2000)
}
