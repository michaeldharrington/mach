import Testing
@testable import MachKit

@Test
func displayStateReflectsActualStatusNotDesiredWhenApplyFails() {
    // User flips toggle ON, but register throws; system status stays false.
    let shown = loginItemDisplayState(
        desired: true,
        apply: { _ in throw LoginItemError.failed },
        readStatus: { false }
    )
    #expect(shown == false)   // must reflect reality, not the user's intent
}

@Test
func displayStateReflectsActualStatusWhenApplySucceeds() {
    let shown = loginItemDisplayState(
        desired: true,
        apply: { _ in },
        readStatus: { true }
    )
    #expect(shown == true)
}

private enum LoginItemError: Error { case failed }
