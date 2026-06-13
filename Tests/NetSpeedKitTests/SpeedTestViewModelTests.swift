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

@MainActor
@Test func iconReflectsConnectionTypeWhenIdle() {
    let vm = SpeedTestViewModel(tester: FakeTester(result: SpeedTestResult(timestamp: Date())),
                                settings: InMemorySettingsStore())
    #expect(vm.iconSystemName == "bolt.fill")   // default .other before any reading
    vm.updateConnection(.wifi)
    #expect(vm.iconSystemName == "wifi")
    vm.updateConnection(.wired)
    #expect(vm.iconSystemName == "cable.connector")
    vm.updateConnection(.other)
    #expect(vm.iconSystemName == "bolt.fill")
}

@MainActor
@Test func iconIsBoltWhileTesting() async {
    // While a (slow) test runs, the icon is the bolt even on wifi; reverts after.
    let slow = SlowFakeTester(
        result: SpeedTestResult(downloadMbps: 10, timestamp: Date(timeIntervalSince1970: 1)),
        cancelledResult: SpeedTestResult(timestamp: Date(timeIntervalSince1970: 2)))
    let vm = SpeedTestViewModel(tester: slow, settings: InMemorySettingsStore())
    vm.updateConnection(.wifi)
    vm.start()
    #expect(vm.isRunning == true)
    #expect(vm.iconSystemName == "bolt.fill")
    await vm.runAndWait()
    #expect(vm.iconSystemName == "wifi")
}

@MainActor
@Test func startWhileFirstRunInFlightDiscardsFirstResult() async {
    // The first run is still sleeping when the second start() cancels it.
    // Only the second (winning) run's result should be persisted, and the
    // cancelled run's result must never appear.
    let winner = SpeedTestResult(downloadMbps: 200, timestamp: Date(timeIntervalSince1970: 10))
    let cancelledMarker = SpeedTestResult(downloadMbps: 1, timestamp: Date(timeIntervalSince1970: 11))
    let settings = InMemorySettingsStore()
    let vm = SpeedTestViewModel(
        tester: SlowFakeTester(result: winner, cancelledResult: cancelledMarker),
        settings: settings)

    vm.start()                 // run A begins sleeping
    await vm.runAndWait()      // start() again cancels A, awaits B

    #expect(vm.isRunning == false)
    #expect(vm.result == winner)
    #expect(vm.result?.downloadMbps != 1)   // the cancelled run never wins
    #expect(settings.lastResult == winner)
}
