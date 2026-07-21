# Mach

A tiny macOS menu bar app that measures your internet speed against Cloudflare's
network and shows it at a glance. Live download/upload/latency, a Wi-Fi or
Ethernet icon reflecting your active connection, and optional automatic retests.

## Features

- **Menu bar readout** — current download speed sits in the menu bar; open the
  menu for download, upload, and latency.
- **Connection-aware icon** — shows a Wi-Fi or Ethernet symbol based on the
  active interface (sees through VPN tunnels), and pulses a bolt while a test runs.
- **Auto-refresh** — optionally retest on an interval; the setting persists.
- **Launch at Login** — toggle from the menu (`SMAppService`, macOS 13+).
- **No Dock icon** — runs as a menu bar accessory.

## Requirements

- macOS 13 (Ventura) or newer
- Swift 6 toolchain (Xcode 16+) to build

## Run it

```sh
bash scripts/make-app.sh   # builds a release binary + Mach.app bundle
open Mach.app              # look in the menu bar, not the Dock
```

To develop without bundling, `swift run` also works (the app forces accessory
mode so no Dock icon appears).

### Install for real

`SMAppService` registers the exact bundle path, so move it somewhere stable
before enabling Launch at Login:

```sh
cp -r Mach.app /Applications/ && open /Applications/Mach.app
```

Then toggle **Launch at Login** from the menu.

## How it measures

Speed tests run against Cloudflare's speed test endpoints via `CloudflareTransport`.
Each run measures latency, then download, then upload. Throughput ignores a
warmup window and measures steady state, so slow-start doesn't skew the result.

Defaults (`SpeedTestConfig`):

| Setting        | Default |
| -------------- | ------- |
| Ping samples   | 5       |
| Test duration  | 4s each direction |
| Warmup ignored | 1s      |
| Parallel streams | 4     |

## Project layout

- `Sources/Mach/` — the SwiftUI menu bar app (`MachApp`, menu, Launch at Login).
- `Sources/MachKit/` — testable core: transport, engine, measurement, view model,
  settings, connectivity. No UI, no `MenuBarExtra`.
- `Tests/MachKitTests/` — unit tests for the core.
- `scripts/make-app.sh` — builds `Mach.app` with an `LSUIElement` Info.plist.

## Tests

```sh
swift test
```

The suite uses fakes for the network transport, so it runs offline and fast.
`Tests/MachKitTests/DiagnoseZero.swift` is a live diagnostic gated behind an env
var — it hits the real network only when set:

```sh
NETSPEED_DIAG=1 swift test
```
