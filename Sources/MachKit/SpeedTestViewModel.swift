import Foundation
import Combine

@MainActor
public final class SpeedTestViewModel: ObservableObject {
    @Published public private(set) var result: SpeedTestResult?
    @Published public private(set) var isRunning = false
    @Published public private(set) var status = "Ready"
    @Published public private(set) var connectionType: ConnectionType = .other

    private let tester: any SpeedTester
    private let settings: SettingsStore
    private var currentTask: Task<Void, Never>?
    private var autoRefreshTask: Task<Void, Never>?

    public init(tester: any SpeedTester, settings: SettingsStore) {
        self.tester = tester
        self.settings = settings
        self.result = settings.lastResult
        applyAutoRefresh()
    }

    // MARK: Display passthroughs

    public var menuBarText: String { result?.menuBarText ?? "—" }
    public var downloadText: String { result?.downloadText ?? "—" }
    public var uploadText: String { result?.uploadText ?? "—" }
    public var pingText: String { result?.pingText ?? "—" }

    /// SF Symbol for the menu-bar icon: the brand bolt while testing, otherwise
    /// the active connection type.
    public var iconSystemName: String {
        if isRunning { return "bolt.fill" }
        switch connectionType {
        case .wifi: return "wifi"
        case .wired: return "cable.connector"
        case .other: return "bolt.fill"
        }
    }

    // MARK: Connection type

    /// Update the current connection type (called by the connectivity monitor).
    public func updateConnection(_ type: ConnectionType) {
        connectionType = type
    }

    // MARK: Running

    /// Begin a test, cancelling any in-flight one. Safe to call from the UI.
    public func start() {
        currentTask?.cancel()
        isRunning = true
        status = "Testing…"
        currentTask = Task { [weak self] in
            guard let self else { return }
            let r = await self.tester.run { _ in }
            if Task.isCancelled {
                self.isRunning = false
                return
            }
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
