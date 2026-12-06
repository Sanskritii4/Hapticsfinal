import Foundation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Observation

// Opt-in upload of quiz results to Firebase, so tests from several testers can be compared.
// Anonymous: Firebase gives each phone a random tester ID. No name, email or location is sent.
// Runs only if GoogleService-Info.plist is in the app; without it the app works exactly as before.
@Observable
final class CloudSync {
    enum State: Equatable {
        case notSetUp            // no GoogleService-Info.plist in the app
        case idle
        case sending
        case sent(Int)           // how many answers the last upload had
        case failed(String)
    }

    private(set) var state: State = .notSetUp
    private(set) var testerID: String?

    init() {
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        testerID = Auth.auth().currentUser?.uid
        state = .idle
    }

    var isSetUp: Bool { state != .notSetUp }
}

extension CloudSync.State {
    var isFailure: Bool { if case .failed = self { return true } else { return false } }
}

extension CloudSync {

    // One quiz session becomes one document in the "quizSessions" collection.
    func upload(quizSet: String, answers: [QuizAnswer], feel: FeelSettings, device: String) {
        guard isSetUp, !answers.isEmpty else { return }
        state = .sending
        Task {
            do {
                // Sign in anonymously the first time; Firebase remembers the ID on this phone.
                let uid: String
                if let user = Auth.auth().currentUser {
                    uid = user.uid
                } else {
                    uid = try await Auth.auth().signInAnonymously().user.uid
                }
                testerID = uid
                let correct = answers.filter(\.isCorrect).count
                let data: [String: Any] = [
                    "testerId": uid,
                    "specVersion": HapticSpec.version,
                    "quizSet": quizSet,
                    "correct": correct,
                    "total": answers.count,
                    "answers": answers.map { ["actual": $0.actual.name, "guess": $0.guess.name, "correct": $0.isCorrect] },
                    "feel": ["strength": Double(feel.strength), "pace": feel.pace,
                             "surroundings": feel.surroundings.rawValue],
                    "device": device,
                    "createdAt": FieldValue.serverTimestamp()
                ]
                try await Firestore.firestore().collection("quizSessions").addDocument(data: data)
                state = .sent(answers.count)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }
}
