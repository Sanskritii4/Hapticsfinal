import Foundation

// When to decide you have gone off route. Plain maths with no GPS or MapKit, so the spec checks can test it on a Mac.
enum OffRouteRule {
    static let radius: Double = 30              // this far from the route line (after GPS error) counts as off
    static let maxGPSAllowance: Double = 15     // allow for GPS error, but at most this much
    static let worstUsableAccuracy: Double = 50 // a reading blurrier than this is skipped
    static let readingsNeeded = 3               // off-route readings in a row before rerouting
    static let rerouteCooldown: Double = 15     // seconds to wait after a reroute, so the new route can settle

    // count: off-route readings in a row so far. fromRoute: metres from the route line. accuracy: GPS error in metres.
    // Returns the new count.
    static func nextCount(_ count: Int, fromRoute: Double, accuracy: Double) -> Int {
        // A very blurry (or invalid) reading can't tell us anything: skip it without resetting the count.
        guard accuracy >= 0, accuracy <= worstUsableAccuracy else { return count }
        // Allow for GPS error, but at most 15 m, so a blurry city signal can't hide a real wrong turn.
        let gap = fromRoute - min(accuracy, maxGPSAllowance)
        return gap > radius ? count + 1 : 0
    }
}
