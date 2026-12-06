import Foundation

// When to play the "turn now" signal. Plain maths with no GPS or MapKit, so the spec checks can test it on a Mac.
enum TurnRule {
    static let nearRadius: Double = 25          // metres from the turn point
    static let maxGPSAllowance: Double = 15     // the circle grows with GPS error, but by at most this much
    static let passedCloseEnough: Double = 50   // you must have got at least this close...
    static let passedMargin: Double = 10        // ...and then moved this much further away

    // distance: metres to the turn now. accuracy: the phone's GPS error in metres.
    // closestSoFar: the nearest you had been before this reading. firedFar: the far warning already played.
    static func shouldFireNow(distance: Double, accuracy: Double, closestSoFar: Double, firedFar: Bool) -> Bool {
        let nearLimit = nearRadius + min(max(accuracy, 0), maxGPSAllowance)
        let passedIt = firedFar && closestSoFar < passedCloseEnough && distance > closestSoFar + passedMargin
        return distance < nearLimit || passedIt
    }
}
