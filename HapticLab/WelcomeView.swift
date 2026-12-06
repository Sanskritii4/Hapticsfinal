import SwiftUI

// Shown once on first launch, so a new user knows where to start.
struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            IconBadge(systemName: "hand.tap.fill", size: 88)
            VStack(spacing: 8) {
                Text("Welcome to HapticLab")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Directions you can feel.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 18) {
                row("hand.tap.fill", "Learn", "Feel the three directions: left, right and straight.")
                row("graduationcap.fill", "Practice", "Test yourself without looking and see your results.")
                row("figure.walk", "Navigate", "Follow a walking route by feel. Demo mode works indoors.")
                row("person.crop.circle", "You", "Set how strong and slow patterns feel, and see your progress.")
            }
            .padding(.horizontal)
            Spacer()
            Text("Use an iPhone to feel the patterns. The Simulator can't vibrate.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: onStart) {
                Text("Start learning")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
        .interactiveDismissDisabled()   // the button is the way in
    }

    private func row(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)   // wrap instead of cutting off
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WelcomeView {}
}
