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
            // Inspect availableInterfaces rather than usesInterfaceType: when a
            // VPN/tunnel is active the path's primary interface is the tunnel
            // (type .other), which makes usesInterfaceType(.wifi/.wiredEthernet)
            // report false even though the real link is Wi-Fi or Ethernet.
            // availableInterfaces still lists the underlying physical interface.
            // Prefer wired (macOS routes over Ethernet when both are connected).
            let interfaceTypes = path.availableInterfaces.map(\.type)
            let type: ConnectionType
            if interfaceTypes.contains(.wiredEthernet) {
                type = .wired
            } else if interfaceTypes.contains(.wifi) {
                type = .wifi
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
