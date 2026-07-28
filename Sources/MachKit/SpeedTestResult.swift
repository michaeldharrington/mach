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
        return "\(Self.speedText(d))↓"
    }

    var downloadText: String { Self.mbpsText(downloadMbps) }
    var uploadText: String { Self.mbpsText(uploadMbps) }

    var pingText: String {
        guard let ms = latencyMs, ms.isFinite else { return "—" }
        return "\(Int(ms.rounded())) ms"
    }

    private static func mbpsText(_ value: Double?) -> String {
        guard let v = value, v.isFinite else { return "—" }
        return "\(Self.speedText(v)) Mbps"
    }

    /// Sub-megabit readings keep one decimal so a slow-but-working link never
    /// displays as "0", which would be indistinguishable from a broken test.
    private static func speedText(_ v: Double) -> String {
        v < 0.95 ? String(format: "%.1f", v) : "\(Int(v.rounded()))"
    }
}
