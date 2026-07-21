import ServiceManagement

/// Thin wrapper over `SMAppService.mainApp` (macOS 13+) so the menu can show
/// and toggle whether NetSpeed starts automatically at login.
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Registers or unregisters the app as a login item. Failures are logged
    /// rather than surfaced — the toggle simply reflects the resulting status.
    static func set(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("LaunchAtLogin: failed to set enabled=\(enabled): \(error)")
        }
    }
}
