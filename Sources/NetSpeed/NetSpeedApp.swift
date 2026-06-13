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
    private let monitor = ConnectivityMonitor()

    init() {
        let settings = UserDefaultsSettingsStore()
        autoRefreshInitial = settings.autoRefreshEnabled
        let engine = SpeedTestEngine(transport: CloudflareTransport())
        let viewModel = SpeedTestViewModel(tester: engine, settings: settings)
        _vm = StateObject(wrappedValue: viewModel)
        monitor.start { type in
            Task { @MainActor in viewModel.updateConnection(type) }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContentView(vm: vm, autoRefresh: autoRefreshInitial)
        } label: {
            TestingBolt(systemName: vm.iconSystemName, isRunning: vm.isRunning)
            Text(vm.menuBarText)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// The menu-bar icon. Pulses while a speed test is running (macOS 14+);
/// falls back to a static image on macOS 13. The symbol name reflects either
/// the bolt (testing) or the active connection type.
private struct TestingBolt: View {
    let systemName: String
    let isRunning: Bool

    var body: some View {
        if #available(macOS 14.0, *) {
            Image(systemName: systemName)
                .symbolEffect(.pulse, isActive: isRunning)
        } else {
            Image(systemName: systemName)
        }
    }
}
