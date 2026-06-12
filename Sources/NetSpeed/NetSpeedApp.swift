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
            TestingBolt(isRunning: vm.isRunning)
            Text(vm.menuBarText)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu-bar bolt icon. Pulses while a speed test is running (macOS 14+);
/// falls back to a static bolt on macOS 13.
private struct TestingBolt: View {
    let isRunning: Bool

    var body: some View {
        if #available(macOS 14.0, *) {
            Image(systemName: "bolt.horizontal.fill")
                .symbolEffect(.pulse, isActive: isRunning)
        } else {
            Image(systemName: "bolt.horizontal.fill")
        }
    }
}
