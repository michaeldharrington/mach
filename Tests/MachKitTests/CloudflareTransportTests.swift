import Testing
import Foundation
@testable import MachKit

private let networkEnabled = ProcessInfo.processInfo.environment["NETSPEED_NETWORK_TESTS"] != nil

@Test
func defaultConfigurationCapsRequestTimeout() {
    let config = CloudflareTransport.defaultConfiguration
    #expect(config.timeoutIntervalForRequest == 10)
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
