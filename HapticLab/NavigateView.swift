import MapKit
import SwiftUI

// Walking navigation by vibration, live or as a demo.
struct NavigateView: View {
    @ObservedObject var nav: HapticNavigator
    @Environment(HapticPlayer.self) private var haptics
    @StateObject private var speech = SpeechInput()
    @State private var query = ""
    @State private var demo = false
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @AppStorage("speakTurns") private var speakTurns = true
    @Environment(\.openURL) private var openURL
    @FocusState private var searchFocused: Bool

    // Close the keyboard so the map is visible, then ask the navigator for a route.
    private func go(live: Bool) {
        searchFocused = false
        nav.start(to: query, live: live)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Map(position: $camera) {
                    UserAnnotation()
                    if let r = nav.route {
                        MapPolyline(r.polyline)
                            .stroke(.blue, lineWidth: 6)
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }

                panel
            }
            .navigationTitle("Navigate")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            nav.prepare()
            nav.speakTurns = speakTurns
            nav.onSignal = { [haptics] signal in haptics.play(signal) }
        }
        .onChange(of: speakTurns) { _, on in nav.speakTurns = on }
        .onChange(of: speech.text) { _, newText in
            if !newText.isEmpty { query = newText }
        }
        .onChange(of: speech.listening) { _, isOn in
            // Saying a place in Live mode starts the route straight away.
            if !isOn && !demo && !query.isEmpty && !nav.isNavigating {
                go(live: true)
            }
        }
        .onChange(of: nav.route) { _, route in
            withAnimation {
                camera = route == nil ? .userLocation(fallback: .automatic) : .automatic
            }
        }
    }

    private var panel: some View {
        VStack(spacing: 12) {
            Picker("Mode", selection: $demo) {
                Text("Live GPS").tag(false)
                Text("Demo").tag(true)
            }
            .pickerStyle(.segmented)
            .disabled(nav.isNavigating)
            .sensoryFeedback(.selection, trigger: demo)

            if demo {
                Label("SIMULATED: turns are played on tap, not from GPS", systemImage: "play.rectangle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.orange, in: Capsule())
            }

            if nav.locationDenied {
                VStack(spacing: 8) {
                    NoticeBanner(text: "Location is off for HapticLab, so routes can't be found. Turn it on in Settings.")
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.bordered)
                }
            }

            if !nav.nextText.isEmpty {
                turnCard
            }

            if !nav.isNavigating {
                searchField
            }

            if demo { demoControls } else { liveControls }

            Toggle(isOn: $speakTurns) {
                Label("Speak turns aloud", systemImage: "speaker.wave.2.fill")
            }
            .font(.subheadline)

            if !nav.locationDenied {   // the banner above already explains it
                Text(nav.status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .fixedSize(horizontal: false, vertical: true)   // show all panel text; the map takes the leftover space
        .background(.regularMaterial)
    }

    private var turnCard: some View {
        HStack(spacing: 14) {
            IconBadge(systemName: nav.nextDirection.icon, tint: nav.nextDirection.tint, size: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(nav.nextText)
                    .font(.headline)
                    .lineLimit(2)
                if !demo {
                    Text("in \(Int(nav.distance)) m · \(nav.metresFromRoute) m from route")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(demo ? "Next: \(nav.nextText)" : "Next: \(nav.nextText), in \(Int(nav.distance)) metres")
    }

    private var searchField: some View {
        VStack(spacing: 4) {
            HStack {
                TextField("Where to? For example, a cafe", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.go)
                    .focused($searchFocused)
                    .onSubmit { go(live: !demo) }
                Button {
                    speech.toggle()
                } label: {
                    Image(systemName: speech.listening ? "mic.fill" : "mic")
                        .font(.title2)
                        .symbolEffect(.pulse, isActive: speech.listening)
                }
                .accessibilityLabel(speech.listening ? "Stop listening" : "Say a destination")
            }
            if !speech.note.isEmpty {
                Text(speech.note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var liveControls: some View {
        if nav.isNavigating {
            Button(role: .destructive) {
                nav.stop()
            } label: {
                Label("End route", systemImage: "xmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .controlSize(.large)
            Label("Keeps buzzing with the screen locked", systemImage: "lock.iphone")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            Button {
                go(live: true)
            } label: {
                Label("Start walking", systemImage: "figure.walk")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Text("Walk outdoors for the best GPS. Use Demo to try it indoors.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var demoControls: some View {
        VStack(spacing: 8) {
            HStack {
                Button {
                    go(live: false)
                } label: {
                    Label("Load route", systemImage: "map")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button {
                    nav.demoNext()
                } label: {
                    Label("Next turn", systemImage: "forward.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(nav.steps.isEmpty)
            }
            .controlSize(.large)
            if !nav.demoLabel.isEmpty {
                Text(nav.demoLabel)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            }
        }
    }
}

#Preview {
    NavigateView(nav: HapticNavigator()).environment(HapticPlayer())
}
