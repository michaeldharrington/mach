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

Only 2xx responses count as measurement data. Cloudflare rate-limits the
download endpoint by volume (HTTP 429 with a 1-byte body, `Retry-After` up to
~an hour), and heavy use — e.g. frequent auto-refresh — can trip it. When the
limit trips mid-test, the chunks that completed still produce a reading; when
a whole phase is limited it shows **—** rather than a bogus 0 and logs the
error under subsystem `com.michaeldharrington.mach` (visible in Console).

## Privacy & security

- **What leaves your machine:** only the speed-test traffic itself — ~25 MB
  downloaded from and uploaded to `speed.cloudflare.com` per run, over HTTPS.
  No accounts, no analytics, no telemetry.
- **What stays local:** your last result and settings live in `UserDefaults` on
  this Mac. Nothing is uploaded.
- **Sandboxed:** the bundle is built with the macOS App Sandbox and only holds
  the `network.client` entitlement (outbound connections). See `Mach.entitlements`.

## Signing

`scripts/make-app.sh` signs the bundle automatically:

- If a **Developer ID Application** certificate is installed, it signs with that.
- Otherwise it signs **ad-hoc** (`-`), which runs fine on the machine that built it.

Two caveats for ad-hoc / unsigned builds:

- **Gatekeeper** may block a copied build — right-click the app → **Open** once to
  approve it.
- **Launch at Login** uses `SMAppService`, which only registers reliably for a
  properly signed bundle. On an ad-hoc build the menu toggle will flip back to
  off if registration is refused (by design — it reflects the real status).

This repo ships **source only** — no notarized binary is distributed. Build your own.

## Project layout

- `Sources/Mach/` — the SwiftUI menu bar app (`MachApp`, menu, Launch at Login).
- `Sources/MachKit/` — testable core: transport, engine, measurement, view model,
  settings, connectivity. No UI, no `MenuBarExtra`.
- `Tests/MachKitTests/` — unit tests for the core.
- `scripts/make-app.sh` — builds `Mach.app` with an `LSUIElement` Info.plist and
  code-signs it (Developer ID if available, else ad-hoc).
- `Mach.entitlements` — App Sandbox + `network.client`.

## Tests

```sh
swift test
```

The suite uses fakes for the network transport, so it runs offline and fast.
A few integration tests hit the real network and are gated behind an env var:

```sh
NETSPEED_NETWORK_TESTS=1 swift test
```
