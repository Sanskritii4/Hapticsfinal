import AudioToolbox
import CoreHaptics
import Observation
import UIKit

// Plays signals. Full Core Haptics patterns while the app is on screen;
// plain counted buzzes ("pocket mode") while it runs in the background,
// because iOS does not play custom haptic patterns for background apps.
@Observable
final class HapticPlayer {
    // What this device's vibration hardware can do, checked once at launch.
    enum DeviceLevel {
        case full       // Taptic Engine: custom strength, sharpness and timing
        case buzzOnly   // no Taptic Engine, but it can vibrate: counted buzzes
        case none       // can't vibrate (Simulator, most iPads)

        var name: String {
            switch self {
            case .full: return "full"
            case .buzzOnly: return "buzzOnly"
            case .none: return "none"
            }
        }
    }

    private(set) var supported = false
    private(set) var level: DeviceLevel = .none
    private(set) var status = "Checking haptics..."
    let personal = Personalization()   // your feel settings and quiz history
    @ObservationIgnored private var engine: CHHapticEngine?

    init() { setup() }

    private func setup() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            #if targetEnvironment(simulator)
            level = .none
            #else
            level = UIDevice.current.userInterfaceIdiom == .phone ? .buzzOnly : .none
            #endif
            status = "This device can't play haptic patterns. The Simulator can't either: use an iPhone to feel them."
            return
        }
        do {
            let e = try CHHapticEngine()
            e.playsHapticsOnly = true
            // Restart automatically if iOS resets the engine.
            e.resetHandler = Self.restartHandler(for: e)
            try e.start()
            engine = e
            supported = true
            level = .full
            status = "Haptics ready"
        } catch {
            status = "Haptics error: \(error.localizedDescription)"
        }
    }

    nonisolated private static func restartHandler(for engine: CHHapticEngine) -> () -> Void {
        { [weak engine] in try? engine?.start() }
    }

    func play(_ s: Signal) {
        // If the engine failed earlier, try to build it again before this signal.
        if engine == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics { setup() }
        // Background, or no working engine: fall back to counted buzzes (see PlaybackRule).
        let inBackground = UIApplication.shared.applicationState == .background
        guard PlaybackRule.route(engineReady: engine != nil, inBackground: inBackground) == .pattern,
              let engine else {
            playPocket(s)
            return
        }
        do {
            let pattern = try CHHapticPattern(events: Self.events(for: s, feel: personal.feel), parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try engine.start()
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // The engine broke mid-route: never drop the signal. Buzz now, rebuild the engine next time.
            status = "Haptic engine failed, using simple buzzes: \(error.localizedDescription)"
            self.engine = nil
            playPocket(s)
        }
    }

    // Counted system buzzes, spaced so each one is felt separately.
    // Urgent plays the whole count a second time after a longer pause.
    func playPocket(_ s: Signal) {
        let buzzGap = 0.6, roundGap = 1.5
        let roundLength = Double(s.pocketBuzzes - 1) * buzzGap + roundGap
        for round in 0..<s.pocketRounds {
            for i in 0..<s.pocketBuzzes {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(round) * roundLength + Double(i) * buzzGap) {
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
            }
        }
    }

    // Encode with the rule table, fit it to your settings, then turn each Pulse into a Core Haptics event.
    static func events(for s: Signal, feel: FeelSettings) -> [CHHapticEvent] {
        HapticAdapter.adapt(HapticEncoder.encode(s.message), to: feel).map { p in
            let params = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: p.strength),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: p.sharpness)
            ]
            switch p.kind {
            case .buzz:
                return CHHapticEvent(eventType: .hapticContinuous, parameters: params,
                                     relativeTime: p.start, duration: p.length)
            case .tap:
                return CHHapticEvent(eventType: .hapticTransient, parameters: params,
                                     relativeTime: p.start)
            }
        }
    }
}
