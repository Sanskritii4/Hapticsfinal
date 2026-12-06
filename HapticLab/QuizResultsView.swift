import SwiftUI

// End-of-test summary. Every number is counted from the answers just given.
struct QuizResultsView: View {
    let quizSet: QuizSet
    let answers: [QuizAnswer]
    let onNewTest: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(CloudSync.self) private var cloud
    @Environment(HapticPlayer.self) private var haptics

    private var correct: Int { answers.filter(\.isCorrect).count }
    private var accuracy: Int { answers.isEmpty ? 0 : correct * 100 / answers.count }

    // How each pattern did: how often it was played, and how often it was guessed right.
    private var perPattern: [(signal: Signal, played: Int, right: Int)] {
        quizSet.options.compactMap { s in
            let played = answers.filter { $0.actual == s }
            guard !played.isEmpty else { return nil }
            return (s, played.count, played.filter(\.isCorrect).count)
        }
    }

    private var mixups: [(text: String, count: Int)] {
        let wrong = answers.filter { !$0.isCorrect }.map { "\($0.actual.name) → heard as \($0.guess.name)" }
        return Dictionary(grouping: wrong, by: { $0 })
            .map { ($0.key, $0.value.count) }
            .sorted { $0.1 > $1.1 }
    }

    // Plain text to paste into notes or a README.
    private var summary: String {
        var lines = ["HapticLab quiz results",
                     "Test: \(quizSet.rawValue) (\(quizSet.options.count) patterns)",
                     "Score: \(correct)/\(answers.count) = \(accuracy)%",
                     "Date: \(Date.now.formatted(date: .abbreviated, time: .shortened))"]
        for p in perPattern { lines.append("- \(p.signal.name): \(p.right)/\(p.played)") }
        for m in mixups { lines.append("Mix-up: \(m.text) ×\(m.count)") }
        return lines.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 4) {
                        Text("\(accuracy)%")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                            .foregroundStyle(accuracy >= 80 ? .green : (accuracy >= 50 ? .orange : .red))
                        Text("\(correct) of \(answers.count) correct")
                            .font(.title3.weight(.medium))
                        Text("\(quizSet.rawValue) test · \(quizSet.options.count) patterns")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical)
                    .accessibilityElement(children: .combine)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("By pattern")
                            .font(.headline)
                        ForEach(perPattern, id: \.signal) { p in
                            patternRow(p.signal, played: p.played, right: p.right)
                        }
                    }
                    .card()

                    if !mixups.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Mix-ups")
                                .font(.headline)
                            ForEach(mixups, id: \.text) { m in
                                HStack {
                                    Text(m.text)
                                    Spacer()
                                    Text("\(m.count)×").foregroundStyle(.secondary).monospacedDigit()
                                }
                                .font(.subheadline)
                            }
                        }
                        .card()
                    }

                    // Only shown if you turned on sharing in the You tab.
                    if haptics.personal.shareResults {
                        switch cloud.state {
                        case .sending:
                            Label("Sharing anonymously…", systemImage: "icloud.and.arrow.up")
                                .font(.footnote).foregroundStyle(.secondary)
                        case .sent:
                            Label("Shared anonymously", systemImage: "checkmark.icloud")
                                .font(.footnote).foregroundStyle(.secondary)
                        case .failed(let message):
                            Label("Couldn't share: \(message)", systemImage: "exclamationmark.icloud")
                                .font(.footnote).foregroundStyle(.red)
                        case .notSetUp, .idle:
                            EmptyView()
                        }
                    }

                    ShareLink(item: summary) {
                        Label("Share results", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                    Text(haptics.personal.shareResults
                         ? "Answers are saved to your learning profile and shared anonymously."
                         : "Answers are saved to your learning profile on this phone. Nothing is uploaded.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Results")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Keep going") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("New test", action: onNewTest)
                }
            }
        }
    }

    private func patternRow(_ s: Signal, played: Int, right: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: s.direction.icon).foregroundStyle(s.direction.tint)
                Text(s.name)
                Spacer()
                Text("\(right)/\(played)").monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.subheadline)
            ProgressView(value: Double(right), total: Double(played))
                .tint(s.direction.tint)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(s.name): \(right) of \(played) correct")
    }
}
