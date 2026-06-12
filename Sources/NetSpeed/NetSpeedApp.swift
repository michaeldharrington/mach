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
