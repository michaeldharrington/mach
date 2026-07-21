import SwiftUI
import NetSpeedKit

struct MenuContentView: View {
    @ObservedObject var vm: SpeedTestViewModel
    @State private var autoRefresh: Bool
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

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
            .onChange(of: autoRefresh) { newValue in
                vm.setAutoRefresh(enabled: newValue)
            }

        Toggle("Launch at Login", isOn: $launchAtLogin)
            .onChange(of: launchAtLogin) { newValue in
                LaunchAtLogin.set(newValue)
            }

        Divider()

        Button("Quit NetSpeed") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
