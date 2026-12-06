import SwiftUI

// App home: four tabs. The navigator lives here so a route keeps running
// when you switch tabs or lock the screen.
struct ContentView: View {
    @State private var haptics = HapticPlayer()
    @State private var cloud = CloudSync()
    @StateObject private var nav = HapticNavigator()
    @AppStorage("seenWelcome") private var seenWelcome = false

    var body: some View {
        TabView {
            Tab("Learn", systemImage: "hand.tap.fill") {
                LearnView()
            }
            Tab("Practice", systemImage: "graduationcap.fill") {
                PracticeView()
            }
            Tab("Navigate", systemImage: "figure.walk") {
                NavigateView(nav: nav)
            }
            Tab("You", systemImage: "person.crop.circle") {
                ProfileView()
            }
        }
        .environment(haptics)
        .environment(cloud)
        // First launch only: a short welcome. Closed for good once "Start learning" is tapped.
        .sheet(isPresented: Binding(get: { !seenWelcome }, set: { seenWelcome = !$0 })) {
            WelcomeView { seenWelcome = true }
        }
    }
}

#Preview {
    ContentView()
}
