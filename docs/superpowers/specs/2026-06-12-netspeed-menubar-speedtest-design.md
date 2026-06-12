# NetSpeed — Menu Bar Speed Test (Design)

**Date:** 2026-06-12
**Status:** Approved — ready for implementation planning
**Location:** `/Users/mh/Thinking/netspeed/`

## Summary

A menu-bar-only macOS app that runs an on-demand internet speed test against
Cloudflare and displays download, upload, and latency. Lives in the top-right
status bar next to wifi / battery / clock. No Dock icon, no main window.

## Scope

| Decision | Choice |
|---|---|
| Audience / distribution | Personal, local only. No sandbox, no notarization, no App Store. Run from Xcode or a locally built `.app`. |
| Backend | Cloudflare (`speed.cloudflare.com`) via `URLSession`. No third-party binaries. |
| Metrics | Download (Mbps), Upload (Mbps), Latency (ms). Packet loss / jitter explicitly out of scope for v1. |
| Triggering | On-demand (click / ⌘R), plus an optional auto-refresh interval the user toggles on/off and sets in minutes. |
| Menu bar display | Icon + download number, e.g. `⚡︎ 142↓`. Subtle animation while a test runs. |
| Dropdown | Native menu list (`MenuBarExtra` default style): Run row, metric rows, auto-refresh submenu, Quit. |

## Architecture

SwiftUI app using the `MenuBarExtra` scene with `LSUIElement = YES` (agent app,
no Dock icon). macOS 13+ deployment target, Swift 6. Four focused units:

| Unit | Responsibility | Depends on |
|---|---|---|
| `NetSpeedApp` | App entry; defines the `MenuBarExtra` scene; binds the bar title and menu content to the view model. | `SpeedTestViewModel` |
| `MenuContentView` | The native menu UI: Run button, Download/Upload/Ping rows, auto-refresh submenu, status line, Quit. | `SpeedTestViewModel` |
| `SpeedTestViewModel` (`@MainActor ObservableObject`) | Holds latest `SpeedTestResult` and `isRunning`; starts/cancels tests; owns the interval timer; loads/saves settings. | `SpeedTestEngine`, `Settings` |
| `SpeedTestEngine` | Pure measurement logic: latency → download → upload against Cloudflare; returns a `SpeedTestResult`; streams progress. Network access via an injectable fetcher protocol so it is testable. | `URLSession` (abstracted) |

### Core data type

```
struct SpeedTestResult {
    var download: Double?   // Mbps, nil if failed/not run
    var upload: Double?     // Mbps
    var latencyMs: Double?  // ms
    var timestamp: Date
}
```

## Measurement Methodology

All phases target Cloudflare endpoints and run sequentially, each reporting
progress so the menu can update live.

- **Latency:** Several small `__down?bytes=0` requests. Take the min/median
  round-trip time, subtracting Cloudflare's `Server-Timing` header
  (`cfRequestDuration`) so we measure network RTT rather than server processing.
- **Download:** `GET __down?bytes=N` over several parallel connections, ramping
  the requested size. Run ~3–5 seconds, discard a slow-start warmup window, and
  compute steady-state Mbps from bytes transferred over elapsed time.
- **Upload:** `POST` a generated payload to `__up`, using the same windowed,
  parallel approach.

Rationale: single-stream TCP underreports on high-bandwidth links, and slow
start skews short tests — parallel streams plus a discarded warmup window are
what produce numbers comparable to real speed tests.

## Data Flow

1. User clicks **Run** (or the interval timer fires).
2. `SpeedTestViewModel` sets `isRunning = true` and spawns a `Task`.
3. `SpeedTestEngine` runs latency → download → upload, streaming progress back.
4. ViewModel publishes updates; the menu-bar title (`⚡︎ <down>↓`) and menu rows
   refresh live.
5. Starting a new test while one is in flight cancels the previous `Task`.

## Error Handling

- Offline / timeout / partial failure → the affected metric renders as `—`.
- The last good result and its timestamp are retained and still shown.
- A short status line in the menu reflects state ("Testing…", "Offline",
  "Failed", or last-run time).
- All network calls carry timeouts; tests are cancellable.

## Persistence

`UserDefaults` stores:
- Auto-refresh enabled (bool)
- Auto-refresh interval (minutes)
- Last `SpeedTestResult` (so the bar shows a number immediately on launch)

## Testing

- **`SpeedTestEngine`** is the testable core. Inject a fetcher protocol (or use a
  `URLProtocol` mock) to feed controlled byte/time samples and assert: Mbps
  computation, warmup-window discarding, parallel-stream aggregation, and
  latency calculation including the `Server-Timing` subtraction.
- **`SpeedTestViewModel`** state transitions (idle → running → done/error, and
  cancellation) are tested against a stub engine.
- UI is intentionally thin and verified manually.

## Project Setup

- New subproject: `/Users/mh/Thinking/netspeed/` (alongside `RTMS`,
  `zoom-team-os`).
- `NetSpeed.xcodeproj`, Swift 6, macOS 13+ deployment target.
- `Info.plist`: `LSUIElement = YES`.
- No App Sandbox entitlement required (personal, local, non-sandboxed build).

## Out of Scope (v1)

- Packet loss / jitter metrics.
- Code signing for distribution, notarization, App Store.
- Background scheduled testing by default (only opt-in interval).
- History / charts of past results.
