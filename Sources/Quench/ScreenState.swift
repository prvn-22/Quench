import AppKit
import CoreGraphics

enum ScreenState {
    /// True when the session is locked or the main display is asleep.
    static func lockedOrAsleep() -> Bool {
        if let d = CGSessionCopyCurrentDictionary() as? [String: Any],
           let locked = d["CGSSessionScreenIsLocked"] as? Bool, locked { return true }
        return CGDisplayIsAsleep(CGMainDisplayID()) != 0
    }
}
