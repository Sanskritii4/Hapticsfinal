import Foundation

// One buzz or tap in a pattern. Plain data with no CoreHaptics, so it's easy to test.
struct Pulse: Equatable {
    enum Kind { case buzz, tap }      // buzz = continuous vibration, tap = short click
    let kind: Kind
    let start: TimeInterval           // seconds from the beginning
    let length: TimeInterval          // 0 for taps
    let strength: Float               // 0...1
    let sharpness: Float              // 0...1 (soft ... crisp)
}

// One buzz inside a direction's rhythm.
struct Beat {
    let start: TimeInterval
    let length: TimeInterval
}

enum HapticEncoder {
    // ---------- RULE TABLE v1.1 ----------
    // Direction -> rhythm
    static let rhythm: [Direction: [Beat]] = [
        .left:     [Beat(start: 0, length: 0.15)],
        .right:    [Beat(start: 0, length: 1.0)],
        .straight: [Beat(start: 0, length: 0.06),
                    Beat(start: 0.16, length: 0.06),
                    Beat(start: 0.32, length: 0.06)]
    ]
    // Urgency -> repetition + sharpness
    static let rounds: [Urgency: Int] = [.calm: 1, .urgent: 2]
    static let sharpness: [Urgency: Float] = [.calm: 0.2, .urgent: 0.8]
    static let roundGap: TimeInterval = 0.3
    // Distance -> soft tail
    static let farPause: TimeInterval = 0.6
    static let farLength: TimeInterval = 0.5
    static let farStrength: Float = 0.5
    // Confirm -> two sharp taps at the end
    static let confirmPause: TimeInterval = 0.7    // longer silence before, so the taps stand alone
    static let confirmTapGap: TimeInterval = 0.25  // further apart, so you feel two clear taps
    // Off route -> a fast rattle of sharp taps, unlike any direction (added in v1.1)
    static let offRouteTaps = 6
    static let offRouteTapGap: TimeInterval = 0.1
    
    // --------------------------------------

    static func encode(_ m: HapticMessage) -> [Pulse] {
        if m.offRoute {
            return (0..<offRouteTaps).map { i in
                Pulse(kind: .tap, start: TimeInterval(i) * offRouteTapGap, length: 0, strength: 1.0, sharpness: 1.0)
            }
        }
        var pulses: [Pulse] = []
        let shape = rhythm[m.direction] ?? []
        let roundLength = shape.map { $0.start + $0.length }.max() ?? 0
        let sharp = sharpness[m.urgency] ?? 0.2
        let count = rounds[m.urgency] ?? 1

        // 1. Direction rhythm, repeated if urgent
        for i in 0..<count {
            let offset = TimeInterval(i) * (roundLength + roundGap)
            for b in shape {
                pulses.append(Pulse(kind: .buzz, start: offset + b.start, length: b.length,
                                    strength: 1.0, sharpness: sharp))
            }
        }
        var end = TimeInterval(count) * roundLength + TimeInterval(count - 1) * roundGap

        // 2. Far tail
        if m.distance == .far {
            let s = end + farPause
            pulses.append(Pulse(kind: .buzz, start: s, length: farLength,
                                strength: farStrength, sharpness: sharp))
            end = s + farLength
        }

        // 3. Confirmation taps
        if m.confirm {
            let s = end + confirmPause
            pulses.append(Pulse(kind: .tap, start: s, length: 0, strength: 1.0, sharpness: 1.0))
            pulses.append(Pulse(kind: .tap, start: s + confirmTapGap, length: 0, strength: 1.0, sharpness: 1.0))
        }
        return pulses
    }
}
