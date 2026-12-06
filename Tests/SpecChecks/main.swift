// Checks that HapticEncoder follows the HapticLang v1.1 rule table in the README.
// Run from the project folder:  ./Tests/run_spec_checks.sh
import Foundation

var failures = 0

func check(_ ok: Bool, _ what: String) {
    print(ok ? "PASS  \(what)" : "FAIL  \(what)")
    if !ok { failures += 1 }
}

func pulses(_ d: Direction, urgent: Bool = false, far: Bool = false, confirm: Bool = false) -> [Pulse] {
    HapticEncoder.encode(Signal(direction: d, urgent: urgent, far: far, confirm: confirm).message)
}

func end(_ p: [Pulse]) -> TimeInterval { p.map { $0.start + $0.length }.max() ?? 0 }

// Direction -> rhythm
let left = pulses(.left), right = pulses(.right), straight = pulses(.straight)
check(left.count == 1 && left[0].length == 0.15, "Left is one short buzz (0.15 s)")
check(right.count == 1 && right[0].length == 1.0, "Right is one long buzz (1.0 s)")
check(straight.count == 3 && straight.allSatisfy { $0.length == 0.06 }, "Straight is three quick taps (0.06 s each)")
check(left != right && right != straight && left != straight, "The three directions are all different")

// Urgency -> repetition + sharpness
for d in Direction.allCases {
    let calm = pulses(d), urgent = pulses(d, urgent: true)
    check(urgent.count == calm.count * 2, "\(d.rawValue) urgent plays the rhythm twice")
    check(calm.allSatisfy { $0.sharpness == 0.2 } && urgent.allSatisfy { $0.sharpness == 0.8 },
          "\(d.rawValue) calm is soft (0.2), urgent is crisp (0.8)")
}

// Distance -> soft tail
for d in Direction.allCases {
    let near = pulses(d), far = pulses(d, far: true)
    let tail = far.last!
    check(far.count == near.count + 1 && tail.strength == 0.5 && tail.length == 0.5,
          "\(d.rawValue) far adds one soft 0.5 s buzz")
    check(abs(tail.start - (end(near) + 0.6)) < 0.0001, "\(d.rawValue) far tail starts 0.6 s after the rhythm")
}

// Confirm -> two sharp taps
let confirmed = pulses(.left, confirm: true)
let taps = confirmed.filter { $0.kind == .tap }
check(taps.count == 2 && taps.allSatisfy { $0.sharpness == 1.0 }, "Confirm adds two sharp taps")
check(taps.count == 2 && abs(taps[1].start - taps[0].start - 0.25) < 0.0001, "Confirm taps are 0.25 s apart")

// Pocket mode counts
check(Signal(direction: .left, urgent: false).pocketBuzzes == 1, "Pocket: left = 1 buzz")
check(Signal(direction: .right, urgent: false).pocketBuzzes == 2, "Pocket: right = 2 buzzes")
check(Signal(direction: .straight, urgent: false).pocketBuzzes == 3, "Pocket: straight = 3 buzzes")
check(Signal(direction: .right, urgent: false, confirm: true).pocketBuzzes == 4, "Pocket: arrived = 4 buzzes")

// Off route (v1.1)
let rattle = HapticEncoder.encode(Signal(direction: .left, urgent: false, offRoute: true).message)
check(rattle.count == 6 && rattle.allSatisfy { $0.kind == .tap && $0.sharpness == 1.0 }, "Off route is six sharp taps")
check(abs(rattle[1].start - rattle[0].start - 0.1) < 0.0001, "Off-route taps are 0.1 s apart")
check(!Direction.allCases.contains { pulses($0) == rattle }, "Off route feels different from every direction")
check(Signal(direction: .left, urgent: false, offRoute: true).pocketBuzzes == 5, "Pocket: off route = 5 buzzes")
check(Signal(direction: .right, urgent: false, far: true).pocketRounds == 1, "Pocket: far warning plays the count once")
check(Signal(direction: .right, urgent: true).pocketRounds == 2, "Pocket: turn now (urgent) plays the count twice")
check(Signal(direction: .right, urgent: false, confirm: true).pocketRounds == 1, "Pocket: arrived plays once")

// Personalisation (HapticProfile.swift)
let base = pulses(.straight)
check(HapticAdapter.adapt(base, to: FeelSettings()) == base, "Default settings leave patterns unchanged")
let soft = HapticAdapter.adapt(base, to: FeelSettings(strength: 0.5))
check(soft.allSatisfy { $0.strength == 0.5 }, "Strength 50% halves every pulse")
let slow = HapticAdapter.adapt(base, to: FeelSettings(pace: 1.5))
check(abs(end(slow) - end(base) * 1.5) < 0.0001, "Pace 1.5 makes the pattern 50% longer")
let street = HapticAdapter.adapt(base, to: FeelSettings(strength: 0.4, surroundings: .street))
check(street.count == base.count * 2 && street.allSatisfy { $0.strength >= 0.8 }, "Busy street: plays twice, at least 80% strength")
let bag = HapticAdapter.adapt(base, to: FeelSettings(strength: 0.4, surroundings: .bag))
check(bag.count == base.count * 2 && bag.allSatisfy { $0.strength == 1.0 }, "In a bag: plays twice at full strength")
check(abs(bag[base.count - 1].start - base.last!.start * 1.3) < 0.0001, "In a bag: 30% slower")

// Learning profile
let L = Signal(direction: .left, urgent: true), R = Signal(direction: .right, urgent: true)
var profile = LearningProfile()
check(profile.weight(for: L) == 1, "No history: every pattern equally likely")
for _ in 0..<4 { profile.record(actual: L, correct: false); profile.record(actual: R, correct: true) }
check(profile.tally(for: L) == Tally(correct: 0, total: 4), "Answers are counted per pattern")
check(profile.overall == Tally(correct: 4, total: 8), "Overall accuracy adds up every answer")
check(profile.weight(for: L) == 3 && profile.weight(for: R) == 1, "Missed pattern weighs 3, mastered pattern weighs 1")
check(profile.pick(from: [L, R], roll: 0.7) == L && profile.pick(from: [L, R], roll: 0.8) == R,
      "Adaptive quiz picks the missed pattern 3 times as often")

// Reading map instructions
check(Direction.from(instructions: "Turn left onto MG Road") == .left, "Reads 'Turn left' as left")
check(Direction.from(instructions: "Bear right") == .right, "Reads 'Bear right' as right")
check(Direction.from(instructions: "Turn right onto Leftwich Rd") == .right, "A street name containing 'left' doesn't fool it")
check(Direction.from(instructions: "Continue onto Brightway") == .straight, "'Brightway' is not read as right")
check(Direction.from(instructions: "Proceed to the route") == .straight, "No turn word means straight")

// Turn now: walk past a turn, one GPS reading at a time. Returns the reading where "turn now" plays, or nil.
func turnNowAt(_ distances: [Double], accuracy: Double) -> Int? {
    var closest = Double.infinity
    for (i, d) in distances.enumerated() {
        if TurnRule.shouldFireNow(distance: d, accuracy: accuracy, closestSoFar: closest, firedFar: true) { return i }
        closest = min(closest, d)
    }
    return nil
}
check(turnNowAt([70, 50, 30, 20, 30], accuracy: 5) == 3, "Turn now: plays inside 25 m with good GPS")
check(turnNowAt([70, 50, 40, 34, 32, 36, 45], accuracy: 10) == 3, "Turn now: GPS never closer than 32 m, with 10 m error it plays at 34 m (circle 35 m)")
check(turnNowAt([70, 50, 40, 32, 31, 33, 38, 42], accuracy: 5) == 7, "Turn now: GPS never inside the circle, plays once you walk 10 m past")
check(turnNowAt([70, 60, 55, 52, 51], accuracy: 5) == nil, "Turn now: doesn't play while you're still 50 m away")
check(!TurnRule.shouldFireNow(distance: 45, accuracy: 60, closestSoFar: 60, firedFar: true), "Turn now: very blurry GPS can't make the circle bigger than 40 m")

// ---------- Reliability: the app under bad conditions ----------

// Turn now under weak GPS and drift.
check(turnNowAt([70, 50, 39, 38, 39], accuracy: 60) == 2, "Weak GPS (60 m error): circle stops at 40 m and turn now still plays")
check(turnNowAt([70, 60, 55, 70, 80], accuracy: 10) == nil, "GPS drift away before reaching the turn doesn't fake a walked-past")
check(turnNowAt([70, 50, 32, 45, 20], accuracy: 5) == 3, "GPS jump near the turn plays turn now a little early, never misses it")

// Off route: feed GPS readings (metres from route, GPS error). Returns the reading where rerouting starts, or nil.
func offRouteAt(_ readings: [(fromRoute: Double, accuracy: Double)]) -> Int? {
    var count = 0
    for (i, r) in readings.enumerated() {
        count = OffRouteRule.nextCount(count, fromRoute: r.fromRoute, accuracy: r.accuracy)
        if count >= OffRouteRule.readingsNeeded { return i }
    }
    return nil
}
check(offRouteAt([(10, 5), (20, 5), (50, 5), (60, 5), (70, 5)]) == 4, "Wrong turn: reroutes after 3 readings in a row off the route")
check(offRouteAt([(50, 40), (55, 40), (60, 40)]) == 2, "Wrong turn in blurry city GPS (40 m error) is still caught")
check(offRouteAt([(5, 10), (60, 10), (8, 10), (62, 10), (7, 10)]) == nil, "GPS drift: single jumps off the route never reroute")
check(offRouteAt([(12, 20), (18, 20), (25, 20)]) == nil, "Walking on the route with fair GPS never reroutes")
check(offRouteAt([(80, 80), (90, 80), (100, 80)]) == nil, "Weak GPS (80 m error): readings are skipped, no false reroute")
check(offRouteAt([(50, 5), (55, 5), (200, 80), (60, 5)]) == 3, "Weak GPS in the middle of a wrong turn: skipped, count kept")
check(offRouteAt([(50, -1), (55, -1), (60, -1)]) == nil, "Invalid GPS reading (no fix) is ignored")

// Haptic engine failure: the signal is never dropped.
check(PlaybackRule.route(engineReady: true, inBackground: false) == .pattern, "Engine working, app on screen: full pattern")
check(PlaybackRule.route(engineReady: false, inBackground: false) == .pocket, "Engine failed: falls back to counted buzzes")
check(PlaybackRule.route(engineReady: true, inBackground: true) == .pocket, "Screen locked: counted buzzes")
check(PlaybackRule.route(engineReady: false, inBackground: true) == .pocket, "Engine failed and screen locked: still counted buzzes")

// Pattern lengths, for the README table
print("\nPattern lengths (seconds):")
for d in Direction.allCases {
    let row = [pulses(d), pulses(d, urgent: true), pulses(d, far: true), pulses(d, urgent: true, far: true)]
        .map { String(format: "%.2f", end($0)) }
    print("  \(d.rawValue): calm \(row[0]) | urgent \(row[1]) | calm+far \(row[2]) | urgent+far \(row[3])")
}

print(failures == 0 ? "\nAll checks passed." : "\n\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
