# NetSpeed — Menu Bar Speed Test Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A menu-bar-only macOS app that runs an on-demand internet speed test against Cloudflare and shows download / upload / latency next to the system wifi & battery icons.

**Architecture:** A Swift Package with two targets. `NetSpeedKit` (library) holds all logic — pure measurement math, the test engine behind a transport protocol, the view model, and settings persistence — and is fully unit-tested with `swift test`. `NetSpeed` (executable) is a thin SwiftUI `MenuBarExtra` app that imports the kit. A `CloudflareTransport` implements the real network calls; the engine is tested against a mock transport so no network is needed in tests.

**Tech Stack:** Swift 6, SwiftUI (`MenuBarExtra`), `URLSession`, Swift Testing (`import Testing`), Swift Package Manager. macOS 13+ deployment target. No third-party dependencies.

**Spec:** `docs/superpowers/specs/2026-06-12-netspeed-menubar-speedtest-design.md`

---

## File Structure

```
netspeed/
├── Package.swift
├── Sources/
│   ├── NetSpeedKit/
│   │   ├── SpeedTestResult.swift      # result model + display formatting (pure)
│   │   ├── Samples.swift              # ThroughputSample, PingSample, mbps()
│   │   ├── Measurement.swift          # steadyStateMbps(), networkLatencyMs() (pure)
│   │   ├── SpeedTestTransport.swift   # transport protocol + config + phase enum
│   │   ├── SpeedTestEngine.swift      # SpeedTester protocol + engine orchestration
│   │   ├── CloudflareTransport.swift  # real URLSession implementation
│   │   ├── SettingsStore.swift        # SettingsStore protocol + UserDefaults impl
│   │   └── SpeedTestViewModel.swift   # @MainActor ObservableObject
│   └── NetSpeed/
│       ├── NetSpeedApp.swift          # @main App + MenuBarExtra + AppDelegate
│       └── MenuContentView.swift      # the native menu UI
├── Tests/
│   └── NetSpeedKitTests/
│       ├── MeasurementTests.swift
│       ├── SpeedTestResultTests.swift
│       ├── SpeedTestEngineTests.swift
│       ├── SettingsStoreTests.swift
│       ├── SpeedTestViewModelTests.swift
│       ├── CloudflareTransportTests.swift   # network, opt-in via env var
│       └── Support/
│           ├── MockTransport.swift
│           └── FakeTester.swift
└── scripts/
    └── make-app.sh                    # bundles the executable into NetSpeed.app
```

**Responsibilities:**
- **Pure functions** (`Measurement.swift`, `mbps`, formatting on `SpeedTestResult`) — no I/O, no clock, trivially testable.
- **`SpeedTestEngine`** — orders the three phases, turns transport errors into `nil` metrics, stamps the result via an injectable clock.
- **`CloudflareTransport`** — the only place that touches the network.
- **`SpeedTestViewModel`** — owns UI state, drives the engine on a cancellable `Task`, persists via `SettingsStore`.
- **`NetSpeed` target** — wiring + SwiftUI only; no logic.

---

## Task 1: Package scaffold

**Files:**
- Create: `Package.swift`
- Create: `Sources/NetSpeedKit/Placeholder.swift`
- Create: `Tests/NetSpeedKitTests/SmokeTests.swift`

- [ ] **Step 1: Create `Package.swift`**

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NetSpeed",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "NetSpeedKit"),
        .executableTarget(
            name: "NetSpeed",
            dependencies: ["NetSpeedKit"]
        ),
        .testTarget(
            name: "NetSpeedKitTests",
            dependencies: ["NetSpeedKit"]
        ),
    ]
)
```

- [ ] **Step 2: Create a placeholder so the library target compiles**

`Sources/NetSpeedKit/Placeholder.swift`:

```swift
// Replaced in later tasks. Exists so the empty target builds.
enum NetSpeedKitPlaceholder {}
```

- [ ] **Step 3: Write a smoke test**

`Tests/NetSpeedKitTests/SmokeTests.swift`:

```swift
import Testing
@testable import NetSpeedKit

@Test func packageBuilds() {
    #expect(true)
}
```

- [ ] **Step 4: Run build and tests to verify the toolchain works**

Run: `cd /Users/mh/Thinking/netspeed && swift test`
Expected: builds successfully, `1 test` passes (`packageBuilds`).

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git init -q
printf '.build/\n.superpowers/\n*.app\n.DS_Store\n' > .gitignore
git add Package.swift Sources Tests .gitignore docs
git commit -q -m "chore: scaffold NetSpeed swift package"
```

---

## Task 2: Result model + display formatting

**Files:**
- Create: `Sources/NetSpeedKit/SpeedTestResult.swift`
- Create: `Tests/NetSpeedKitTests/SpeedTestResultTests.swift`
- Delete: `Sources/NetSpeedKit/Placeholder.swift`

- [ ] **Step 1: Write the failing test**

`Tests/NetSpeedKitTests/SpeedTestResultTests.swift`:

```swift
import Testing
import Foundation
@testable import NetSpeedKit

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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SpeedTestResultTests`
Expected: FAIL — `cannot find 'SpeedTestResult' in scope`.

- [ ] **Step 3: Write minimal implementation**

Delete `Sources/NetSpeedKit/Placeholder.swift`, then create `Sources/NetSpeedKit/SpeedTestResult.swift`:

```swift
import Foundation

/// One completed (or partial) speed-test measurement.
/// Any metric may be `nil` if that phase failed.
public struct SpeedTestResult: Equatable, Sendable, Codable {
    public var downloadMbps: Double?
    public var uploadMbps: Double?
    public var latencyMs: Double?
    public var timestamp: Date

    public init(downloadMbps: Double? = nil,
                uploadMbps: Double? = nil,
                latencyMs: Double? = nil,
                timestamp: Date) {
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.latencyMs = latencyMs
        self.timestamp = timestamp
    }
}

public extension SpeedTestResult {
    /// Compact text shown in the menu bar next to the bolt icon, e.g. "142↓".
    var menuBarText: String {
        guard let d = downloadMbps else { return "—" }
        return "\(Int(d.rounded()))↓"
    }

    var downloadText: String { Self.mbpsText(downloadMbps) }
    var uploadText: String { Self.mbpsText(uploadMbps) }

    var pingText: String {
        guard let ms = latencyMs else { return "—" }
        return "\(Int(ms.rounded())) ms"
    }

    private static func mbpsText(_ value: Double?) -> String {
        guard let v = value else { return "—" }
        return "\(Int(v.rounded())) Mbps"
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter SpeedTestResultTests`
Expected: PASS (3 tests).

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add SpeedTestResult model with display formatting"
```

---

## Task 3: Throughput math (mbps + steady-state)

**Files:**
- Create: `Sources/NetSpeedKit/Samples.swift`
- Create: `Sources/NetSpeedKit/Measurement.swift`
- Create: `Tests/NetSpeedKitTests/MeasurementTests.swift`

- [ ] **Step 1: Write the failing test**

`Tests/NetSpeedKitTests/MeasurementTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter MeasurementTests`
Expected: FAIL — `cannot find 'mbps'` / `ThroughputSample` in scope.

- [ ] **Step 3: Write minimal implementation**

`Sources/NetSpeedKit/Samples.swift`:

```swift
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
```

`Sources/NetSpeedKit/Measurement.swift`:

```swift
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter MeasurementTests`
Expected: PASS (5 tests).

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add throughput sample types and steady-state math"
```

---

## Task 4: Latency math

**Files:**
- Modify: `Sources/NetSpeedKit/Measurement.swift`
- Modify: `Tests/NetSpeedKitTests/MeasurementTests.swift`

- [ ] **Step 1: Add the failing test**

Append to `Tests/NetSpeedKitTests/MeasurementTests.swift`:

```swift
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter MeasurementTests`
Expected: FAIL — `cannot find 'networkLatencyMs' in scope`.

- [ ] **Step 3: Add the implementation**

Append to `Sources/NetSpeedKit/Measurement.swift`:

```swift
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
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter MeasurementTests`
Expected: PASS (9 tests total in the file).

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add median network latency calculation"
```

---

## Task 5: Transport protocol, config, and phase

**Files:**
- Create: `Sources/NetSpeedKit/SpeedTestTransport.swift`

This task defines interfaces only; it is exercised by the engine tests in Task 6 (no standalone test — a protocol has no behavior to assert).

- [ ] **Step 1: Create the protocol, config, and phase enum**

`Sources/NetSpeedKit/SpeedTestTransport.swift`:

```swift
import Foundation

/// Abstracts the network so the engine can be tested with a mock.
public protocol SpeedTestTransport: Sendable {
    func pingSamples(count: Int) async throws -> [PingSample]
    func downloadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample]
    func uploadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample]
}

/// Tunable parameters for a run.
public struct SpeedTestConfig: Sendable {
    public var pingCount: Int
    public var testDuration: TimeInterval
    public var warmup: TimeInterval
    public var parallel: Int

    public init(pingCount: Int = 5,
                testDuration: TimeInterval = 4,
                warmup: TimeInterval = 1,
                parallel: Int = 4) {
        self.pingCount = pingCount
        self.testDuration = testDuration
        self.warmup = warmup
        self.parallel = parallel
    }
}

/// Emitted as the engine moves through the test so the UI can show progress.
public enum SpeedTestPhase: Sendable, Equatable {
    case latency, download, upload, finished
}
```

- [ ] **Step 2: Verify it compiles**

Run: `swift build`
Expected: builds with no errors.

- [ ] **Step 3: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources
git commit -q -m "feat: add transport protocol, config, and phase enum"
```

---

## Task 6: Speed test engine

**Files:**
- Create: `Sources/NetSpeedKit/SpeedTestEngine.swift`
- Create: `Tests/NetSpeedKitTests/Support/MockTransport.swift`
- Create: `Tests/NetSpeedKitTests/SpeedTestEngineTests.swift`

- [ ] **Step 1: Write the mock transport (test support)**

`Tests/NetSpeedKitTests/Support/MockTransport.swift`:

```swift
import Foundation
@testable import NetSpeedKit

struct StubError: Error {}

struct MockTransport: SpeedTestTransport {
    var ping: Result<[PingSample], Error>
    var download: Result<[ThroughputSample], Error>
    var upload: Result<[ThroughputSample], Error>

    func pingSamples(count: Int) async throws -> [PingSample] { try ping.get() }
    func downloadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        try download.get()
    }
    func uploadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        try upload.get()
    }
}
```

- [ ] **Step 2: Write the failing engine test**

`Tests/NetSpeedKitTests/SpeedTestEngineTests.swift`:

```swift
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
```

- [ ] **Step 3: Run test to verify it fails**

Run: `swift test --filter SpeedTestEngineTests`
Expected: FAIL — `cannot find 'SpeedTestEngine' in scope`.

- [ ] **Step 4: Write the implementation**

`Sources/NetSpeedKit/SpeedTestEngine.swift`:

```swift
import Foundation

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
        let latency = await attempt {
            networkLatencyMs(samples: try await transport.pingSamples(count: config.pingCount))
        }

        onPhase(.download)
        let download = await attempt {
            steadyStateMbps(
                samples: try await transport.downloadSamples(duration: config.testDuration,
                                                             parallel: config.parallel),
                warmup: config.warmup)
        }

        onPhase(.upload)
        let upload = await attempt {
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

    /// Run a throwing producer; on any error (including cancellation) yield nil.
    private func attempt(_ work: () async throws -> Double) async -> Double? {
        try? await work()
    }
}
```

- [ ] **Step 5: Run test to verify it passes**

Run: `swift test --filter SpeedTestEngineTests`
Expected: PASS (3 tests).

- [ ] **Step 6: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add speed test engine with phase reporting"
```

---

## Task 7: Cloudflare transport (real network)

**Files:**
- Create: `Sources/NetSpeedKit/CloudflareTransport.swift`
- Create: `Tests/NetSpeedKitTests/CloudflareTransportTests.swift`

The implementation is integration code (real HTTP). It is verified by an opt-in
network test, gated behind an env var so the normal `swift test` stays offline
and fast.

- [ ] **Step 1: Write the implementation**

`Sources/NetSpeedKit/CloudflareTransport.swift`:

```swift
import Foundation

/// Measures against Cloudflare's public speed-test endpoints.
public struct CloudflareTransport: SpeedTestTransport {
    private let session: URLSession
    private static let base = "https://speed.cloudflare.com"
    private static let chunkBytes = 25_000_000   // 25 MB per request

    public init(session: URLSession = .shared) {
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
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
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
                        let elapsed = Double((clock.now - start).components.seconds)
                                    + Double((clock.now - start).components.attoseconds) / 1e18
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
```

- [ ] **Step 2: Write the opt-in network test**

`Tests/NetSpeedKitTests/CloudflareTransportTests.swift`:

```swift
import Testing
import Foundation
@testable import NetSpeedKit

private let networkEnabled = ProcessInfo.processInfo.environment["NETSPEED_NETWORK_TESTS"] != nil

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
```

- [ ] **Step 3: Verify it compiles and offline tests still pass**

Run: `swift test`
Expected: PASS. The two Cloudflare tests report as skipped (env var not set).

- [ ] **Step 4: Verify against the real network (manual)**

Run: `NETSPEED_NETWORK_TESTS=1 swift test --filter CloudflareTransportTests`
Expected: PASS — prints a non-zero download speed and a plausible latency. Requires internet.

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add Cloudflare transport with opt-in network tests"
```

---

## Task 8: Settings store

**Files:**
- Create: `Sources/NetSpeedKit/SettingsStore.swift`
- Create: `Tests/NetSpeedKitTests/SettingsStoreTests.swift`

- [ ] **Step 1: Write the failing test**

`Tests/NetSpeedKitTests/SettingsStoreTests.swift`:

```swift
import Testing
import Foundation
@testable import NetSpeedKit

@Test func userDefaultsStoreRoundTripsSettings() throws {
    let suite = "netspeed.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let store = UserDefaultsSettingsStore(defaults: defaults)

    // Defaults when nothing stored yet.
    #expect(store.autoRefreshEnabled == false)
    #expect(store.autoRefreshMinutes == 15)
    #expect(store.lastResult == nil)

    store.autoRefreshEnabled = true
    store.autoRefreshMinutes = 30
    store.lastResult = SpeedTestResult(downloadMbps: 142, uploadMbps: 24,
                                       latencyMs: 11, timestamp: Date(timeIntervalSince1970: 5))

    // A fresh instance reads back the same values.
    let reopened = UserDefaultsSettingsStore(defaults: defaults)
    #expect(reopened.autoRefreshEnabled == true)
    #expect(reopened.autoRefreshMinutes == 30)
    #expect(reopened.lastResult?.downloadMbps == 142)
    #expect(reopened.lastResult?.timestamp == Date(timeIntervalSince1970: 5))
}
```

- [ ] **Step 2: Run test to verify it fails**

Run: `swift test --filter SettingsStoreTests`
Expected: FAIL — `cannot find 'UserDefaultsSettingsStore' in scope`.

- [ ] **Step 3: Write the implementation**

`Sources/NetSpeedKit/SettingsStore.swift`:

```swift
import Foundation

public protocol SettingsStore: AnyObject {
    var autoRefreshEnabled: Bool { get set }
    var autoRefreshMinutes: Int { get set }
    var lastResult: SpeedTestResult? { get set }
}

public final class UserDefaultsSettingsStore: SettingsStore {
    private let defaults: UserDefaults
    private enum Key {
        static let enabled = "autoRefreshEnabled"
        static let minutes = "autoRefreshMinutes"
        static let lastResult = "lastResult"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var autoRefreshEnabled: Bool {
        get { defaults.bool(forKey: Key.enabled) }
        set { defaults.set(newValue, forKey: Key.enabled) }
    }

    public var autoRefreshMinutes: Int {
        get {
            let stored = defaults.integer(forKey: Key.minutes)
            return stored == 0 ? 15 : stored   // 0 == unset -> default 15
        }
        set { defaults.set(newValue, forKey: Key.minutes) }
    }

    public var lastResult: SpeedTestResult? {
        get {
            guard let data = defaults.data(forKey: Key.lastResult) else { return nil }
            return try? JSONDecoder().decode(SpeedTestResult.self, from: data)
        }
        set {
            guard let value = newValue, let data = try? JSONEncoder().encode(value) else {
                defaults.removeObject(forKey: Key.lastResult)
                return
            }
            defaults.set(data, forKey: Key.lastResult)
        }
    }
}
```

- [ ] **Step 4: Run test to verify it passes**

Run: `swift test --filter SettingsStoreTests`
Expected: PASS (1 test).

- [ ] **Step 5: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add UserDefaults-backed settings store"
```

---

## Task 9: View model

**Files:**
- Create: `Sources/NetSpeedKit/SpeedTestViewModel.swift`
- Create: `Tests/NetSpeedKitTests/Support/FakeTester.swift`
- Create: `Tests/NetSpeedKitTests/SpeedTestViewModelTests.swift`

- [ ] **Step 1: Write the fake tester and an in-memory store (test support)**

`Tests/NetSpeedKitTests/Support/FakeTester.swift`:

```swift
import Foundation
@testable import NetSpeedKit

struct FakeTester: SpeedTester {
    let result: SpeedTestResult
    func run(onPhase: @Sendable @escaping (SpeedTestPhase) -> Void) async -> SpeedTestResult {
        onPhase(.finished)
        return result
    }
}

final class InMemorySettingsStore: SettingsStore {
    var autoRefreshEnabled = false
    var autoRefreshMinutes = 15
    var lastResult: SpeedTestResult?
    init(lastResult: SpeedTestResult? = nil) { self.lastResult = lastResult }
}
```

- [ ] **Step 2: Write the failing test**

`Tests/NetSpeedKitTests/SpeedTestViewModelTests.swift`:

```swift
import Testing
import Foundation
@testable import NetSpeedKit

@MainActor
@Test func viewModelLoadsLastResultOnInit() {
    let saved = SpeedTestResult(downloadMbps: 99, timestamp: Date(timeIntervalSince1970: 1))
    let vm = SpeedTestViewModel(tester: FakeTester(result: saved),
                                settings: InMemorySettingsStore(lastResult: saved))
    #expect(vm.result?.downloadMbps == 99)
    #expect(vm.menuBarText == "99↓")
    #expect(vm.isRunning == false)
}

@MainActor
@Test func runStoresResultAndTogglesRunning() async {
    let produced = SpeedTestResult(downloadMbps: 142, uploadMbps: 24,
                                   latencyMs: 11, timestamp: Date(timeIntervalSince1970: 2))
    let settings = InMemorySettingsStore()
    let vm = SpeedTestViewModel(tester: FakeTester(result: produced), settings: settings)

    await vm.runAndWait()

    #expect(vm.isRunning == false)
    #expect(vm.result == produced)
    #expect(settings.lastResult == produced)
    #expect(vm.menuBarText == "142↓")
    #expect(vm.downloadText == "142 Mbps")
    #expect(vm.pingText == "11 ms")
}

@MainActor
@Test func menuBarTextIsDashWithNoResult() {
    let vm = SpeedTestViewModel(tester: FakeTester(result: SpeedTestResult(timestamp: Date())),
                                settings: InMemorySettingsStore())
    #expect(vm.menuBarText == "—")
    #expect(vm.downloadText == "—")
}

@MainActor
@Test func startTwiceCompletesCleanly() async {
    let produced = SpeedTestResult(downloadMbps: 50, timestamp: Date(timeIntervalSince1970: 3))
    let vm = SpeedTestViewModel(tester: FakeTester(result: produced), settings: InMemorySettingsStore())
    vm.start()
    await vm.runAndWait()   // second start cancels the first, then we await the latest
    #expect(vm.isRunning == false)
    #expect(vm.result?.downloadMbps == 50)
}
```

- [ ] **Step 3: Run test to verify it fails**

Run: `swift test --filter SpeedTestViewModelTests`
Expected: FAIL — `cannot find 'SpeedTestViewModel' in scope`.

- [ ] **Step 4: Write the implementation**

`Sources/NetSpeedKit/SpeedTestViewModel.swift`:

```swift
import Foundation
import Combine

@MainActor
public final class SpeedTestViewModel: ObservableObject {
    @Published public private(set) var result: SpeedTestResult?
    @Published public private(set) var isRunning = false
    @Published public private(set) var status = "Ready"

    private let tester: any SpeedTester
    private let settings: SettingsStore
    private var currentTask: Task<Void, Never>?
    private var autoRefreshTask: Task<Void, Never>?

    public init(tester: any SpeedTester, settings: SettingsStore) {
        self.tester = tester
        self.settings = settings
        self.result = settings.lastResult
    }

    // MARK: Display passthroughs

    public var menuBarText: String { result?.menuBarText ?? "—" }
    public var downloadText: String { result?.downloadText ?? "—" }
    public var uploadText: String { result?.uploadText ?? "—" }
    public var pingText: String { result?.pingText ?? "—" }

    // MARK: Running

    /// Begin a test, cancelling any in-flight one. Safe to call from the UI.
    public func start() {
        currentTask?.cancel()
        isRunning = true
        status = "Testing…"
        currentTask = Task { [weak self] in
            guard let self else { return }
            let r = await self.tester.run { _ in }
            if Task.isCancelled { return }
            self.result = r
            self.settings.lastResult = r
            self.isRunning = false
            self.status = "Done"
        }
    }

    /// Test helper: start and await completion of the current run.
    public func runAndWait() async {
        start()
        await currentTask?.value
    }

    // MARK: Auto-refresh

    /// Apply the persisted auto-refresh setting. Verified manually (timer-based).
    public func applyAutoRefresh() {
        autoRefreshTask?.cancel()
        guard settings.autoRefreshEnabled else { return }
        let minutes = settings.autoRefreshMinutes
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(minutes * 60))
                if Task.isCancelled { return }
                self?.start()
            }
        }
    }

    public func setAutoRefresh(enabled: Bool) {
        settings.autoRefreshEnabled = enabled
        applyAutoRefresh()
    }
}
```

- [ ] **Step 5: Run test to verify it passes**

Run: `swift test --filter SpeedTestViewModelTests`
Expected: PASS (4 tests).

- [ ] **Step 6: Run the full suite**

Run: `swift test`
Expected: PASS — all offline tests green; Cloudflare tests skipped.

- [ ] **Step 7: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources Tests
git commit -q -m "feat: add SpeedTestViewModel with cancellable runs and auto-refresh"
```

---

## Task 10: SwiftUI menu bar UI

**Files:**
- Create: `Sources/NetSpeed/NetSpeedApp.swift`
- Create: `Sources/NetSpeed/MenuContentView.swift`

UI is not unit-tested; it is verified by running the app (Task 11).

- [ ] **Step 1: Write the menu content view**

`Sources/NetSpeed/MenuContentView.swift`:

```swift
import SwiftUI
import NetSpeedKit

struct MenuContentView: View {
    @ObservedObject var vm: SpeedTestViewModel
    @State private var autoRefresh: Bool

    init(vm: SpeedTestViewModel, autoRefresh: Bool) {
        self.vm = vm
        _autoRefresh = State(initialValue: autoRefresh)
    }

    var body: some View {
        Button(vm.isRunning ? "Testing…" : "Run Speed Test") { vm.start() }
            .keyboardShortcut("r")
            .disabled(vm.isRunning)

        Divider()

        Text("Download: \(vm.downloadText)")
        Text("Upload: \(vm.uploadText)")
        Text("Ping: \(vm.pingText)")

        Divider()

        Toggle("Auto-refresh", isOn: $autoRefresh)
            .onChange(of: autoRefresh) { newValue in   // single-param form for macOS 13; two-param onChange requires macOS 14
                vm.setAutoRefresh(enabled: newValue)
            }

        Divider()

        Button("Quit NetSpeed") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
```

- [ ] **Step 2: Write the app entry point**

`Sources/NetSpeed/NetSpeedApp.swift`:

```swift
import SwiftUI
import AppKit
import NetSpeedKit

/// Forces "accessory" mode (no Dock icon) even when launched without an
/// LSUIElement Info.plist, e.g. via `swift run`.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct NetSpeedApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    @StateObject private var vm: SpeedTestViewModel
    private let autoRefreshInitial: Bool

    init() {
        let settings = UserDefaultsSettingsStore()
        autoRefreshInitial = settings.autoRefreshEnabled
        let engine = SpeedTestEngine(transport: CloudflareTransport())
        _vm = StateObject(wrappedValue: SpeedTestViewModel(tester: engine, settings: settings))
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(vm: vm, autoRefresh: autoRefreshInitial)
        } label: {
            Image(systemName: "bolt.horizontal.fill")
            Text(vm.menuBarText)
        }
        .menuBarExtraStyle(.menu)
    }
}
```

- [ ] **Step 3: Verify it builds**

Run: `swift build`
Expected: builds with no errors.

- [ ] **Step 4: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add Sources
git commit -q -m "feat: add MenuBarExtra app and menu content view"
```

---

## Task 11: App bundle + end-to-end verification

**Files:**
- Create: `scripts/make-app.sh`

- [ ] **Step 1: Write the bundling script**

`scripts/make-app.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN=$(swift build -c release --show-bin-path)/NetSpeed
APP="NetSpeed.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/NetSpeed"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>NetSpeed</string>
  <key>CFBundleIdentifier</key><string>com.michaeldharrington.netspeed</string>
  <key>CFBundleExecutable</key><string>NetSpeed</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

echo "Built $APP"
```

- [ ] **Step 2: Make it executable and build the app**

Run:
```bash
cd /Users/mh/Thinking/netspeed
chmod +x scripts/make-app.sh
./scripts/make-app.sh
```
Expected: prints `Built NetSpeed.app`, and `NetSpeed.app` exists in the project root.

- [ ] **Step 3: Launch and verify end to end (manual)**

Run: `open /Users/mh/Thinking/netspeed/NetSpeed.app`

Verify:
- A bolt icon with `—` appears in the menu bar (top right), no Dock icon.
- Clicking it shows: **Run Speed Test**, a divider, Download/Upload/Ping rows (all `—`), **Auto-refresh** toggle, **Quit NetSpeed**.
- Click **Run Speed Test** → the item label changes to "Testing…"; within a few seconds the menu bar shows a download number (e.g. `142↓`) and the rows fill in with real Mbps / ms values.
- Toggle **Auto-refresh** on, then off — no crash.
- **Quit NetSpeed** removes the icon and exits.

- [ ] **Step 4: Commit**

```bash
cd /Users/mh/Thinking/netspeed
git add scripts
git commit -q -m "chore: add app bundling script for menu-bar app"
```

---

## Definition of Done

- `swift test` passes with all offline tests green (Cloudflare tests skipped).
- `NETSPEED_NETWORK_TESTS=1 swift test --filter CloudflareTransportTests` passes on a live connection.
- `NetSpeed.app` launches as a menu-bar-only app showing `⚡ <download>↓`, runs an on-demand test on click reporting download / upload / ping, persists the last result across launches, and supports an optional auto-refresh toggle.
