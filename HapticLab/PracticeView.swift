import SwiftUI

// Which patterns a quiz uses. Each set tests one idea, so results can be compared.
enum QuizSet: String, CaseIterable, Identifiable {
    case directions = "Directions"
    case distance = "Near / Far"
    case urgency = "Calm / Urgent"

    var id: Self { self }

    var options: [Signal] {
        switch self {
        case .directions:   // 3 patterns: just left, right, straight
            return Direction.allCases.map { Signal(direction: $0, urgent: true) }
        case .distance:     // 6 patterns: each direction, near and far
            return Direction.allCases.flatMap {
                [Signal(direction: $0, urgent: true), Signal(direction: $0, urgent: true, far: true)]
            }
        case .urgency:      // 6 patterns: each direction, calm and urgent
            return Direction.allCases.flatMap {
                [Signal(direction: $0, urgent: false), Signal(direction: $0, urgent: true)]
            }
        }
    }

    // The small line under each answer button.
    func subtitle(for s: Signal) -> String? {
        switch self {
        case .directions: return nil
        case .distance: return s.far ? "Far" : "Near"
        case .urgency: return s.urgent ? "Urgent" : "Calm"
        }
    }
}

// One answered question.
struct QuizAnswer {
    let actual: Signal
    let guess: Signal
    var isCorrect: Bool { actual == guess }
}

// Quiz: feel a pattern, guess which one it was. All numbers come from the answers list.
struct PracticeView: View {
    @Environment(HapticPlayer.self) private var haptics
    @Environment(CloudSync.self) private var cloud
    @State private var uploadedCount = 0   // answers already shared, so "Keep going" doesn't send them twice
    @State private var quizSet: QuizSet = .directions
    @State private var current: Signal?
    @State private var answers: [QuizAnswer] = []
    @State private var lastAnswer: QuizAnswer?
    @State private var waiting = false
    @State private var showResults = false

    private var correct: Int { answers.filter(\.isCorrect).count }
    private var accuracy: Int { answers.isEmpty ? 0 : correct * 100 / answers.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if !haptics.supported {
                        NoticeBanner(text: haptics.status)
                    }

                    Picker("Test", selection: $quizSet) {
                        ForEach(QuizSet.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!answers.isEmpty)   // finish or reset before switching tests
                    .accessibilityHint("Choose which patterns the quiz uses")

                    if haptics.personal.adaptiveQuiz {
                        Label("Adaptive: patterns you miss come up more often", systemImage: "brain.head.profile")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 12) {
                        statTile("Score", "\(correct) / \(answers.count)")
                        statTile("Accuracy", "\(accuracy)%")
                    }

                    playButton

                    feedbackView
                        .frame(minHeight: 24)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("What did you feel?")
                            .font(.headline)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(quizSet.options, id: \.self) { s in
                                answerButton(s)
                            }
                        }
                    }
                    .card()

                    if !answers.isEmpty {
                        Button {
                            shareNewAnswers()
                            showResults = true
                        } label: {
                            Label("Finish and see results", systemImage: "chart.bar.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)

                        Button("Reset", role: .destructive, action: reset)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Practice")
            .sheet(isPresented: $showResults, onDismiss: {
                if current != nil { nextQuestion() }   // "Keep going" carries on with a fresh pattern
            }) {
                QuizResultsView(quizSet: quizSet, answers: answers) {
                    showResults = false
                    reset()
                }
            }
        }
    }

    private var playButton: some View {
        Button {
            if let c = current { haptics.play(c) } else { nextQuestion() }
        } label: {
            VStack(spacing: 6) {
                Image(systemName: current == nil ? "play.fill" : "arrow.counterclockwise")
                    .font(.system(size: 40, weight: .bold))
                Text(current == nil ? "Start" : "Replay")
                    .font(.headline)
            }
            .foregroundStyle(.white)
            .frame(width: 140, height: 140)
            .background(Color.accentColor.gradient, in: Circle())
            .shadow(color: .accentColor.opacity(0.3), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(current == nil ? "Start quiz" : "Replay pattern")
    }

    @ViewBuilder private var feedbackView: some View {
        if let a = lastAnswer, waiting {
            if a.isCorrect {
                Label("Correct, it was \(a.actual.name)", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label("Not quite, it was \(a.actual.name)", systemImage: "xmark.circle.fill")
                    .foregroundStyle(.red)
            }
        } else {
            Text(current == nil ? "Tap Start to feel your first pattern" : "Choose the pattern you felt")
                .foregroundStyle(.secondary)
        }
    }

    private func answerButton(_ s: Signal) -> some View {
        Button { answer(s) } label: {
            VStack(spacing: 6) {
                Image(systemName: s.direction.icon)
                    .font(.title2.weight(.semibold))
                Text(s.direction.rawValue)
                    .font(.subheadline.weight(.medium))
                if let sub = quizSet.subtitle(for: s) {
                    Text(sub)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 80)
        }
        .buttonStyle(.bordered)
        .tint(s.direction.tint)
        .disabled(current == nil || waiting)
        .accessibilityLabel(s.name)
    }

    private func statTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold().monospacedDigit())
                .contentTransition(.numericText())
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func nextQuestion() {
        // Adaptive quiz: weighted by your history. Otherwise every pattern is equally likely.
        current = haptics.personal.adaptiveQuiz
            ? haptics.personal.learning.pick(from: quizSet.options, roll: Double.random(in: 0..<1))
            : quizSet.options.randomElement()
        if let c = current { haptics.play(c) }
    }

    // No extra UI vibration here on purpose: it would be confused with the next pattern.
    private func answer(_ guess: Signal) {
        guard let actual = current else { return }
        let a = QuizAnswer(actual: actual, guess: guess)
        haptics.personal.learning.record(actual: actual, correct: a.isCorrect)   // builds your learning profile
        withAnimation {
            answers.append(a)
            lastAnswer = a
        }
        // Short pause so the result can be read before the next pattern plays.
        waiting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            waiting = false
            if !showResults && current != nil { nextQuestion() }   // not after Finish or Reset
        }
    }

    // If you turned sharing on, send this session's new answers (anonymous).
    private func shareNewAnswers() {
        guard haptics.personal.shareResults, uploadedCount < answers.count else { return }
        cloud.upload(quizSet: quizSet.rawValue, answers: Array(answers[uploadedCount...]),
                     feel: haptics.personal.feel, device: haptics.level.name)
        uploadedCount = answers.count
    }

    private func reset() {
        uploadedCount = 0
        withAnimation {
            answers = []
            current = nil
            lastAnswer = nil
        }
    }
}

#Preview {
    PracticeView().environment(HapticPlayer()).environment(CloudSync())
}
