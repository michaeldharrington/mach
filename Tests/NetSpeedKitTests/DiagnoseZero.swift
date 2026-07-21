import Testing
import Foundation
@testable import NetSpeedKit

private let diagEnabled = ProcessInfo.processInfo.environment["NETSPEED_DIAG"] != nil

@Test(.enabled(if: diagEnabled))
func diagnoseZeroResult() async throws {
    let transport = CloudflareTransport()
    let config = SpeedTestConfig()  // production defaults: 4s, warmup 1s, parallel 4

    for run in 1...6 {
        let dl = try await transport.downloadSamples(duration: config.testDuration, parallel: config.parallel)
        let ul = try await transport.uploadSamples(duration: config.testDuration, parallel: config.parallel)
        let dlSpeed = steadyStateMbps(samples: dl, warmup: config.warmup)
        let ulSpeed = steadyStateMbps(samples: ul, warmup: config.warmup)

        print("=== RUN \(run) ===")
        print("DOWNLOAD steady=\(dlSpeed) Mbps  samples=\(dl.count)")
        for s in dl { print("  dl bytes=\(s.cumulativeBytes) elapsed=\(String(format: "%.3f", s.elapsed))") }
        print("UPLOAD steady=\(ulSpeed) Mbps  samples=\(ul.count)")
        for s in ul { print("  ul bytes=\(s.cumulativeBytes) elapsed=\(String(format: "%.3f", s.elapsed))") }
    }
}
