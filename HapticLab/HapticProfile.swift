import Foundation

// Personalisation rules. Plain data with no CoreHaptics, so the spec checks can test them on a Mac.

// Where you are. Changes how strongly and how often a signal plays.
enum Surroundings: String, CaseIterable, Codable {
    case quiet = "Quiet"
    case street = "Busy street"
    case bag = "In a bag"

    var help: String {
        switch self {
        case .quiet: return "Patterns play exactly as designed."
        case .street: return "At least 80% strength, and every signal plays twice so you don't miss it."
        case .bag: return "Full strength, 30% slower, and every signal plays twice, to get through a bag or thick clothes."
        }
    }
}

// Your own settings for how patterns feel.
struct FeelSettings: Codable, Equatable {
    var strength: Float = 1.0              // 0.4 ... 1.0, multiplies every pulse
    var pace: Double = 1.0                 // 1.0 = as designed, 1.6 = 60% slower
    var surroundings: Surroundings = .quiet
}

enum HapticAdapter {
    // ---------- PERSONALISATION RULES ----------
    static let streetMinStrength: Float = 0.8
    static let bagSlowdown = 1.3
    static let repeatGap: TimeInterval = 0.6   // pause before the second play in noisy surroundings
    // -------------------------------------------

    // Takes a pattern from the rule table and fits it to your settings.
    static func adapt(_ pulses: [Pulse], to f: FeelSettings) -> [Pulse] {
        let timeScale = f.pace * (f.surroundings == .bag ? bagSlowdown : 1)
        var out = pulses.map { p -> Pulse in
            var strength = p.strength * f.strength
            if f.surroundings == .street { strength = max(strength, streetMinStrength) }
            if f.surroundings == .bag { strength = 1.0 }
            return Pulse(kind: p.kind, start: p.start * timeScale, length: p.length * timeScale,
                         strength: strength, sharpness: p.sharpness)
        }
        // Noisy surroundings: play the whole pattern a second time.
        if f.surroundings != .quiet, let end = out.map({ $0.start + $0.length }).max() {
            out += out.map { p in
                Pulse(kind: p.kind, start: p.start + end + repeatGap, length: p.length,
                      strength: p.strength, sharpness: p.sharpness)
            }
        }
        return out
    }
}

// How many times you got one pattern right.
struct Tally: Codable, Equatable {
    var correct = 0
    var total = 0
    var accuracy: Double? { total == 0 ? nil : Double(correct) / Double(total) }
}

// Your quiz history across every session, kept on this phone.
struct LearningProfile: Codable, Equatable {
    var tallies: [String: Tally] = [:]   // keyed by the signal's name, e.g. "Left · Far"

    mutating func record(actual: Signal, correct: Bool) {
        var t = tallies[actual.name] ?? Tally()
        t.total += 1
        if correct { t.correct += 1 }
        tallies[actual.name] = t
    }

    func tally(for s: Signal) -> Tally { tallies[s.name] ?? Tally() }

    var overall: Tally {
        tallies.values.reduce(Tally()) { Tally(correct: $0.correct + $1.correct, total: $0.total + $1.total) }
    }

    // How often the quiz should pick a pattern: the ones you miss come up more.
    // 100% right → 1, 50% → 2, 0% → 3. Fewer than 3 answers → 1 (not enough to judge yet).
    func weight(for s: Signal) -> Double {
        let t = tally(for: s)
        guard t.total >= 3, let acc = t.accuracy else { return 1 }
        return 1 + 2 * (1 - acc)
    }

    // Weighted random pick. `roll` is a random number from 0 to 1 (passed in so it can be tested).
    func pick(from options: [Signal], roll: Double) -> Signal? {
        let weights = options.map { weight(for: $0) }
        var target = roll * weights.reduce(0, +)
        for (s, w) in zip(options, weights) {
            if target < w { return s }
            target -= w
        }
        return options.last
    }
}
