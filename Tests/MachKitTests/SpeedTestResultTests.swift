import Testing
import Foundation
@testable import MachKit

@Test func menuBarTextShowsRoundedDownload() {
    let r = SpeedTestResult(downloadMbps: 142.4, timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.menuBarText == "142↓")
}

@Test func menuBarTextIsDashWhenNoDownload() {
    let r = SpeedTestResult(timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.menuBarText == "—")
}

@Test func metricTextFormatsUnitsAndDashes() {
    let r = SpeedTestResult(downloadMbps: 142.4, uploadMbps: 23.6,
                            latencyMs: 11.2, timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.downloadText == "142 Mbps")
    #expect(r.uploadText == "24 Mbps")
    #expect(r.pingText == "11 ms")

    let empty = SpeedTestResult(timestamp: Date(timeIntervalSince1970: 0))
    #expect(empty.downloadText == "—")
    #expect(empty.uploadText == "—")
    #expect(empty.pingText == "—")
}

@Test func menuBarTextRoundsUp() {
    let r = SpeedTestResult(downloadMbps: 141.6, timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.menuBarText == "142↓")
}

@Test func subMegabitSpeedsShowADecimalInsteadOfZero() {
    // A real-but-slow measurement must be distinguishable from failure.
    let r = SpeedTestResult(downloadMbps: 0.44, uploadMbps: 0.06,
                            timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.menuBarText == "0.4↓")
    #expect(r.downloadText == "0.4 Mbps")
    #expect(r.uploadText == "0.1 Mbps")
}

@Test func nonFiniteMetricsRenderAsDash() {
    let r = SpeedTestResult(downloadMbps: .nan, uploadMbps: .infinity,
                            latencyMs: .nan, timestamp: Date(timeIntervalSince1970: 0))
    #expect(r.menuBarText == "—")
    #expect(r.downloadText == "—")
    #expect(r.uploadText == "—")
    #expect(r.pingText == "—")
}
