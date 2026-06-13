import Foundation
import Network

/// The kind of network interface currently carrying traffic.
public enum ConnectionType: Sendable, Equatable {
    case wifi
    case wired
    case other
}

/// Watches the system network path and reports the active interface type.
/// Thin wrapper over NWPathMonitor — integration code, not unit-tested.
public final class ConnectivityMonitor {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.michaeldharrington.netspeed.connectivity")

    public init() {}

    /// Begin monitoring. `onChange` fires on a background queue whenever the
    /// active interface type changes; hop to the main actor before touching UI.
    public func start(onChange: @escaping @Sendable (ConnectionType) -> Void) {
        monitor.pathUpdateHandler = { path in
            let type: ConnectionType
            if path.usesInterfaceType(.wifi) {
                type = .wifi
            } else if path.usesInterfaceType(.wiredEthernet) {
                type = .wired
            } else {
                type = .other
            }
            onChange(type)
        }
        monitor.start(queue: queue)
    }

    public func stop() {
        monitor.cancel()
    }
}
