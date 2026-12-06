import Foundation

// HapticLang spec. Bump this when the rules change.
enum HapticSpec {
    static let version = "1.1"   // 1.1 added the off-route signal
}

enum Direction: String, CaseIterable, Codable {
    case left = "Left"
    case right = "Right"
    case straight = "Straight"

    // Reads a map instruction like "Turn right onto Leftwich Rd".
    // Uses the FIRST whole word "left" or "right", so street names can't fool it.
    static func from(instructions: String) -> Direction {
        let words = instructions.lowercased().split { !$0.isLetter }
        for word in words {
            if word == "left" { return .left }
            if word == "right" { return .right }
        }
        return .straight
    }
}

enum Urgency: String, Codable, CaseIterable {
    case calm = "Calm"
    case urgent = "Urgent"
}

enum Distance: String, Codable, CaseIterable {
    case near = "Near"
    case far = "Far"
}

// One message in the haptic language: what the phone wants to say.
// Codable, so a message can be saved or sent as JSON.
struct HapticMessage: Codable, Hashable {
    var version: String = HapticSpec.version
    var direction: Direction
    var urgency: Urgency
    var distance: Distance
    var confirm: Bool = false
    var offRoute: Bool = false   // "you've gone the wrong way"; replaces the direction rhythm
}

// The simple form the screens and the navigator use.
struct Signal: Hashable {
    let direction: Direction
    let urgent: Bool
    var far: Bool = false
    var confirm: Bool = false
    var offRoute: Bool = false

    // Full label, so quiz answers like "Left" and "Left · Far" can be told apart.
    var name: String {
        if offRoute { return "Off route" }
        var parts = [direction.rawValue]
        if urgent { parts.append("Urgent") }
        if far { parts.append("Far") }
        if confirm { parts.append("Confirm") }
        return parts.joined(separator: " · ")
    }

    var message: HapticMessage {
        HapticMessage(direction: direction,
                      urgency: urgent ? .urgent : .calm,
                      distance: far ? .far : .near,
                      confirm: confirm,
                      offRoute: offRoute)
    }

    // Pocket mode: iOS only allows plain system buzzes in the background,
    // so each signal becomes a count. Arrival (confirm) is always 4, off route is 5.
    var pocketBuzzes: Int {
        if offRoute { return 5 }
        if confirm { return 4 }
        switch direction {
        case .left: return 1
        case .right: return 2
        case .straight: return 3
        }
    }

    // Pocket mode: urgent ("turn now") plays the count twice, so it feels different from the far warning.
    var pocketRounds: Int { urgent && !confirm && !offRoute ? 2 : 1 }
}
