import Foundation

// How to play a signal. Plain logic with no Core Haptics, so the spec checks can test the fallback on a Mac.
enum PlaybackRule {
    enum Route: Equatable {
        case pattern   // full Core Haptics pattern
        case pocket    // counted system buzzes: always works on an iPhone
    }

    // engineReady: the Core Haptics engine is running. inBackground: the app is not on screen.
    static func route(engineReady: Bool, inBackground: Bool) -> Route {
        engineReady && !inBackground ? .pattern : .pocket
    }
}
