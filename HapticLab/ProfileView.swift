import SwiftUI

// "You" tab: what your phone can do, how you like patterns to feel, and how well you know them.
struct ProfileView: View {
    @Environment(HapticPlayer.self) private var haptics
    @Environment(CloudSync.self) private var cloud
    @State private var confirmReset = false

    var body: some View {
        @Bindable var personal = haptics.personal
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    deviceCard
                    feelCard(personal: $personal)
                    learningCard(personal: $personal)
                    shareCard(personal: $personal)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("You")
        }
    }

    // MARK: Device

    private var deviceCard: some View {
        let (icon, title, text): (String, String, String) = switch haptics.level {
        case .full:
            ("iphone.radiowaves.left.and.right", "Taptic Engine found",
             "Full patterns, with custom duration, intensity and sharpness.")
        case .buzzOnly:
            ("iphone", "Basic vibration only",
             "No Taptic Engine, so every signal plays as counted buzzes: left 1, right 2, straight 3.")
        case .none:
            ("iphone.slash", "This device can't vibrate",
             "The Simulator and most iPads have no vibration motor. Patterns are drawn on screen only.")
        }
        return VStack(alignment: .leading, spacing: 10) {
            Label("Your device", systemImage: "cpu").font(.headline)
            HStack(alignment: .top, spacing: 12) {
                IconBadge(systemName: icon)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(text).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("With the screen locked, iOS only allows simple buzzes, so turns become counts.")
                .font(.footnote).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    // MARK: Feel

    private func feelCard(personal: Bindable<Personalization>) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("How patterns feel", systemImage: "slider.horizontal.3").font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                Text("Strength: \(Int(personal.wrappedValue.feel.strength * 100))%")
                    .font(.subheadline.weight(.medium))
                Slider(value: personal.feel.strength, in: 0.4...1.0, step: 0.1)
                    .accessibilityLabel("Strength")
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(personal.wrappedValue.feel.pace == 1 ? "Pace: as designed"
                     : "Pace: \(Int((personal.wrappedValue.feel.pace - 1) * 100))% slower")
                    .font(.subheadline.weight(.medium))
                Slider(value: personal.feel.pace, in: 1.0...1.6, step: 0.1)
                    .accessibilityLabel("Pace")
                    .accessibilityHint("Slower spreads the buzzes out, which can make them easier to tell apart")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Surroundings").font(.subheadline.weight(.medium))
                Picker("Surroundings", selection: personal.feel.surroundings) {
                    ForEach(Surroundings.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                Text(personal.wrappedValue.feel.surroundings.help)
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                ForEach(Direction.allCases, id: \.self) { d in
                    Button {
                        haptics.play(Signal(direction: d, urgent: false))
                    } label: {
                        Label(d.rawValue, systemImage: d.icon)
                            .font(.subheadline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(d.tint)
                    .accessibilityHint("Plays \(d.rawValue) with your settings")
                }
            }

            if personal.wrappedValue.feel != FeelSettings() {
                Button("Back to default") { personal.wrappedValue.feel = FeelSettings() }
                    .font(.subheadline)
            }
        }
        .card()
    }

    // MARK: Learning profile

    private func learningCard(personal: Bindable<Personalization>) -> some View {
        let learning = personal.wrappedValue.learning
        let overall = learning.overall
        // Every pattern you've been quizzed on, weakest first; ties in name order so the list doesn't jump around.
        let rows = learning.tallies.sorted {
            let a = $0.value.accuracy ?? 0, b = $1.value.accuracy ?? 0
            return a != b ? a < b : $0.key < $1.key
        }

        return VStack(alignment: .leading, spacing: 12) {
            Label("Learning profile", systemImage: "chart.bar.xaxis").font(.headline)

            if overall.total == 0 {
                Text("Take a quiz in Practice to build your profile. Every answer is counted here.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("\(overall.correct) of \(overall.total) right overall (\(percent(overall.accuracy)))")
                    .font(.title3.bold().monospacedDigit())
                ForEach(rows, id: \.key) { name, t in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name).font(.subheadline.weight(.medium))
                            Spacer()
                            Text("\(t.correct)/\(t.total) · \(percent(t.accuracy))")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: t.accuracy ?? 0)
                            .tint((t.accuracy ?? 0) < 0.7 ? .orange : .green)
                    }
                    .accessibilityElement(children: .combine)
                }
                if let weakest = rows.first, weakest.value.total >= 3, (weakest.value.accuracy ?? 1) < 1 {
                    Label("Weakest so far: \(weakest.key)", systemImage: "scope")
                        .font(.footnote).foregroundStyle(.orange)
                }
            }

            Toggle("Quiz my weak patterns more", isOn: personal.adaptiveQuiz)
                .font(.subheadline)

            Text("Saved on this phone. Only shared if you turn on sharing below.")
                .font(.footnote).foregroundStyle(.secondary)

            if overall.total > 0 {
                Button("Reset learning profile", role: .destructive) { confirmReset = true }
                    .font(.subheadline)
                    .confirmationDialog("Delete all saved quiz answers?", isPresented: $confirmReset,
                                        titleVisibility: .visible) {
                        Button("Delete history", role: .destructive) {
                            personal.wrappedValue.learning = LearningProfile()
                        }
                    }
            }
        }
        .card()
    }

    // MARK: Sharing (Firebase)

    private func shareCard(personal: Bindable<Personalization>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Share quiz results", systemImage: "icloud.and.arrow.up").font(.headline)
            if cloud.isSetUp {
                Toggle("Share my results anonymously", isOn: personal.shareResults)
                    .font(.subheadline)
                Text("When you finish a quiz, its answers, your feel settings and your device type are sent with a random tester ID, to help compare results across testers. No name, email or location. Off by default.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let status = statusText {
                    Text(status).font(.footnote.weight(.medium))
                        .foregroundStyle(cloud.state.isFailure ? .red : .secondary)
                }
            } else {
                Text("Not set up in this build. Quiz results stay on this phone.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
    }

    private var statusText: String? {
        switch cloud.state {
        case .notSetUp, .idle: return nil
        case .sending: return "Sending…"
        case .sent(let n): return "Last quiz shared (\(n) answers)."
        case .failed(let message): return "Couldn't share: \(message)"
        }
    }

    private func percent(_ value: Double?) -> String {
        "\(Int(((value ?? 0) * 100).rounded()))%"
    }
}

#Preview {
    ProfileView().environment(HapticPlayer()).environment(CloudSync())
}
