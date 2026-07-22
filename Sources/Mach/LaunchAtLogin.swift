import ServiceManagement

/// Thin wrapper over `SMAppService.mainApp` (macOS 13+) so the menu can show
/// and toggle whether Mach starts automatically at login.
enum LaunchAtLogin {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// Registers or unregisters the app as a login item. Throws if the system
    /// rejects the change (e.g. an unsigned build) so the caller can reflect the
    /// real resulting status instead of the requested one.
    static func apply(_ enabled: Bool) throws {
        if enabled {
            if SMAppService.mainApp.status != .enabled {
                try SMAppService.mainApp.register()
            }
        } else if SMAppService.mainApp.status == .enabled {
            try SMAppService.mainApp.unregister()
        }
    }
}
