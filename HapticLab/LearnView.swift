import SwiftUI

// Learn the language: one card per direction, with modifiers to try.
struct LearnView: View {
    @Environment(HapticPlayer.self) private var haptics
    @State private var urgent = false
    @State private var far = false
    @State private var confirm = false

    private func signal(_ d: Direction) -> Signal {
        Signal(direction: d, urgent: urgent, far: far, confirm: confirm)
    }

    // Longest pattern on screen, so every card uses the same time scale.
    private var sharedDuration: TimeInterval {
        Direction.allCases
            .flatMap { HapticAdapter.adapt(HapticEncoder.encode(signal($0).message), to: haptics.personal.feel) }
            .map { $0.start + max($0.length, 0.05) }
            .max() ?? 1
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if !haptics.supported {
                        NoticeBanner(text: haptics.status)
                    }

                    Text("Tap a card to feel its pattern. Add modifiers to feel how they change it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if haptics.personal.feel != FeelSettings() {
                        Label("Fitted to your settings in the You tab", systemImage: "slider.horizontal.3")
                            .font(.footnote)
                            .foregroundStyle(Color.accentColor)
                    }

                    HStack(spacing: 8) {
                        modifierToggle("Urgent", icon: "bolt.fill", isOn: $urgent,
                                       hint: "Repeats the pattern and makes it sharper")
                        modifierToggle("Far", icon: "point.topleft.down.to.point.bottomright.curvepath", isOn: $far,
                                       hint: "Adds a soft buzz at the end, meaning the turn is still ahead")
                        modifierToggle("Confirm", icon: "checkmark.circle.fill", isOn: $confirm,
                                       hint: "Adds two sharp taps at the end, meaning arrived")
                    }
                    .sensoryFeedback(.selection, trigger: [urgent, far, confirm])

                    ForEach(Direction.allCases, id: \.self) { d in
                        PatternCard(signal: signal(d), feel: haptics.personal.feel, duration: sharedDuration) {
                            haptics.play(signal(d))
                        }
                    }

                    Text("If you go the wrong way")
                        .font(.headline)
                        .padding(.top, 4)
                    // Fixed pattern: the modifiers above don't change it.
                    let offRoute = Signal(direction: .straight, urgent: false, offRoute: true)
                    PatternCard(signal: offRoute, feel: haptics.personal.feel, duration: sharedDuration) {
                        haptics.play(offRoute)
                    }

                    PocketGuide()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Learn")
        }
    }

    private func modifierToggle(_ title: String, icon: String, isOn: Binding<Bool>, hint: String) -> some View {
        // Solid colour when on, grey when off, so the state is obvious at a glance.
        Toggle(isOn: isOn.animation(.snappy)) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isOn.wrappedValue ? Color.white : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background(isOn.wrappedValue ? Color.accentColor : Color(.tertiarySystemFill), in: Capsule())
        }
        .toggleStyle(.button)
        .buttonStyle(.plain)
        .accessibilityHint(hint)
    }
}

private struct PatternCard: View {
    let signal: Signal
    let feel: FeelSettings
    let duration: TimeInterval
    let action: () -> Void

    // The pattern exactly as it will play: rule table, then your settings.
    private var pulses: [Pulse] { HapticAdapter.adapt(HapticEncoder.encode(signal.message), to: feel) }
    @State private var playStart: Date?   // set while the pattern is playing

    private var end: TimeInterval { pulses.map { $0.start + $0.length }.max() ?? 0 }
    private var length: String { String(format: "%.2f s", end) }
    // The raw numbers behind the pattern: duration, intensity, sharpness (felt as frequency).
    private var details: String {
        let strength = pulses.map(\.strength).max() ?? 0
        let sharp = pulses.map(\.sharpness).max() ?? 0
        let count = pulses.count == 1 ? "1 pulse" : "\(pulses.count) pulses"
        return String(format: "%@ · intensity %.1f · sharpness %.1f · %@", length, strength, sharp, count)
    }

    // Play, and show a moving line for exactly as long as the vibration lasts.
    private func play() {
        let started = Date.now
        playStart = started
        action()
        DispatchQueue.main.asyncAfter(deadline: .now() + end + 0.15) {
            if playStart == started { playStart = nil }
        }
    }

    var body: some View {
        Button(action: play) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconBadge(systemName: signal.icon, tint: signal.tint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(signal.title)
                            .font(.headline)
                        Text(signal.feel)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "play.circle.fill")
                        .font(.title)
                        .foregroundStyle(signal.tint)
                        .accessibilityHidden(true)
                }
                WaveformView(pulses: pulses, tint: signal.tint, duration: duration)
                    .frame(height: 40)
                    .overlay {
                        if let playStart {
                            Playhead(start: playStart, length: end, scale: duration)
                        }
                    }
                Text(details)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .card()
            .overlay(   // outline the card while it plays, so it's visible on video
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(signal.tint, lineWidth: playStart == nil ? 0 : 3)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(signal.name). \(signal.feel), \(length)")
        .accessibilityHint("Plays the vibration pattern")
        .accessibilityAddTraits(.isButton)
    }
}

// A line that moves across the waveform in time with the vibration.
// Only used in Learn: in Practice it would give the answer away.
private struct Playhead: View {
    let start: Date
    let length: TimeInterval   // how long this pattern lasts
    let scale: TimeInterval    // the time span the waveform is drawn over

    var body: some View {
        TimelineView(.animation) { context in
            let t = min(context.date.timeIntervalSince(start), length)
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.primary)
                    .frame(width: 2)
                    .offset(x: geo.size.width * CGFloat(t / max(scale, 0.5)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// What the phone does with the screen locked.
private struct PocketGuide: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("In your pocket", systemImage: "lock.iphone")
                .font(.headline)
            Text("With the screen locked, iOS only allows simple buzzes, so turns become counts. The far warning plays the count once; turn now plays it twice. Turn on spoken turns in Navigate to also hear them.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                row("Left", "1 buzz")
                row("Right", "2 buzzes")
                row("Straight", "3 buzzes")
                row("Arrived", "4 buzzes")
                row("Off route", "5 buzzes")
            }
            .font(.subheadline)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func row(_ what: String, _ count: String) -> some View {
        GridRow {
            Text(what).fontWeight(.medium)
            Text(count).foregroundStyle(.secondary)
        }
    }
}

#Preview {
    LearnView().environment(HapticPlayer())
}
