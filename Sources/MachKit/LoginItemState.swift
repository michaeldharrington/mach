import Foundation

/// Pure decision for what a "Launch at Login" toggle should display.
///
/// Attempts to apply the user's `desired` state, then reports the *actual*
/// resulting status. If `apply` throws (e.g. the app isn't signed, so
/// `SMAppService.register()` fails), the returned value reflects reality — so
/// the UI can't show "on" while registration silently failed.
public func loginItemDisplayState(
    desired: Bool,
    apply: (Bool) throws -> Void,
    readStatus: () -> Bool
) -> Bool {
    try? apply(desired)
    return readStatus()
}
