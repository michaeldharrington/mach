import Foundation

/// One completed (or partial) speed-test measurement.
/// Any metric may be `nil` if that phase failed.
public struct SpeedTestResult: Equatable, Sendable, Codable {
    public var downloadMbps: Double?
    public var uploadMbps: Double?
    public var latencyMs: Double?
    public var timestamp: Date

    public init(downloadMbps: Double? = nil,
                uploadMbps: Double? = nil,
                latencyMs: Double? = nil,
                timestamp: Date) {
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.latencyMs = latencyMs
        self.timestamp = timestamp
    }
}

public extension SpeedTestResult {
    /// Compact text shown in the menu bar next to the bolt icon, e.g. "142↓".
    var menuBarText: String {
        guard let d = downloadMbps, d.isFinite else { return "—" }
        return "\(Int(d.rounded()))↓"
    }

    var downloadText: String { Self.mbpsText(downloadMbps) }
    var uploadText: String { Self.mbpsText(uploadMbps) }

    var pingText: String {
        guard let ms = latencyMs, ms.isFinite else { return "—" }
        return "\(Int(ms.rounded())) ms"
    }

    private static func mbpsText(_ value: Double?) -> String {
        guard let v = value, v.isFinite else { return "—" }
        return "\(Int(v.rounded())) Mbps"
    }
}
