import Testing
import Foundation
@testable import NetSpeedKit

@MainActor
@Test func viewModelLoadsLastResultOnInit() {
    let saved = SpeedTestResult(downloadMbps: 99, timestamp: Date(timeIntervalSince1970: 1))
    let vm = SpeedTestViewModel(tester: FakeTester(result: saved),
                                settings: InMemorySettingsStore(lastResult: saved))
    #expect(vm.result?.downloadMbps == 99)
    #expect(vm.menuBarText == "99↓")
    #expect(vm.isRunning == false)
}

@MainActor
@Test func runStoresResultAndTogglesRunning() async {
    let produced = SpeedTestResult(downloadMbps: 142, uploadMbps: 24,
                                   latencyMs: 11, timestamp: Date(timeIntervalSince1970: 2))
    let settings = InMemorySettingsStore()
    let vm = SpeedTestViewModel(tester: FakeTester(result: produced), settings: settings)

    await vm.runAndWait()

    #expect(vm.isRunning == false)
    #expect(vm.result == produced)
    #expect(settings.lastResult == produced)
    #expect(vm.menuBarText == "142↓")
    #expect(vm.downloadText == "142 Mbps")
    #expect(vm.pingText == "11 ms")
}

@MainActor
@Test func menuBarTextIsDashWithNoResult() {
    let vm = SpeedTestViewModel(tester: FakeTester(result: SpeedTestResult(timestamp: Date())),
                                settings: InMemorySettingsStore())
    #expect(vm.menuBarText == "—")
    #expect(vm.downloadText == "—")
}

@MainActor
@Test func startTwiceCompletesCleanly() async {
    let produced = SpeedTestResult(downloadMbps: 50, timestamp: Date(timeIntervalSince1970: 3))
    let vm = SpeedTestViewModel(tester: FakeTester(result: produced), settings: InMemorySettingsStore())
    vm.start()
    await vm.runAndWait()   // second start cancels the first, then we await the latest
    #expect(vm.isRunning == false)
    #expect(vm.result?.downloadMbps == 50)
}
