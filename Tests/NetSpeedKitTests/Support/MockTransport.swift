import Foundation
@testable import NetSpeedKit

struct StubError: Error {}

struct MockTransport: SpeedTestTransport {
    var ping: Result<[PingSample], Error>
    var download: Result<[ThroughputSample], Error>
    var upload: Result<[ThroughputSample], Error>

    func pingSamples(count: Int) async throws -> [PingSample] { try ping.get() }
    func downloadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        try download.get()
    }
    func uploadSamples(duration: TimeInterval, parallel: Int) async throws -> [ThroughputSample] {
        try upload.get()
    }
}
