import Foundation
import Observation

// Your feel settings and quiz history, saved on this phone (UserDefaults).
@Observable
final class Personalization {
    var feel: FeelSettings { didSet { Self.save(feel, as: "feel") } }
    var learning: LearningProfile { didSet { Self.save(learning, as: "learning") } }
    var adaptiveQuiz: Bool { didSet { UserDefaults.standard.set(adaptiveQuiz, forKey: "adaptiveQuiz") } }
    // Off until you turn it on: share quiz results anonymously (see CloudSync).
    var shareResults: Bool { didSet { UserDefaults.standard.set(shareResults, forKey: "shareResults") } }

    init() {
        feel = Self.load("feel") ?? FeelSettings()
        learning = Self.load("learning") ?? LearningProfile()
        adaptiveQuiz = UserDefaults.standard.object(forKey: "adaptiveQuiz") as? Bool ?? true
        shareResults = UserDefaults.standard.bool(forKey: "shareResults")
    }

    private static func save<T: Encodable>(_ value: T, as key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
