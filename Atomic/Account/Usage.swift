import AtomicCore
import SwiftUI

/// What the statistics and the achievements count, each kept as a number in the settings.
enum Usage: String {
    case elements, calculations, searches, tables, dictionary, randomElements, games, perfectGames

    var key: String { "usage.\(rawValue)" }

    var total: Int { UserDefaults.standard.integer(forKey: key) }

    static func count(_ usage: Usage) { UserDefaults.standard.set(usage.total + 1, forKey: usage.key) }

    /// Another device has counted further.
    func raise(to count: Int) { if count > total { UserDefaults.standard.set(count, forKey: key) } }

    /// The ones that an account counts, by the numbers that the platforms share.
    static let shared: [(id: String, usage: Usage)] = [("1", .elements), ("2", .calculations), ("3", .searches)]
}

/// The achievements are the other apps', whose texts are in English in every language.
struct Achievement: Identifiable {
    /// The platforms share it, so it must not change.
    let number: Int
    let title: String
    let text: String
    let usage: Usage
    let goal: Int

    var id: Int { number }
    var reached: Int { min(usage.total, goal) }

    static let all = [
        Achievement(number: 1, title: "It's a start!", text: "Open information about elements 10 times", usage: .elements, goal: 10),
        Achievement(
            number: 2, title: "Chemical Junior Certified!", text: "Open information about elements 100 times", usage: .elements,
            goal: 100
        ),
        Achievement(
            number: 3, title: "Chemical Professional Certified!", text: "Open information about elements 1000 times",
            usage: .elements, goal: 1000
        ),
        Achievement(
            number: 4, title: "Chemical Obsession Certified!", text: "Open information about elements 10000 times",
            usage: .elements, goal: 10000
        ),
        Achievement(
            number: 5, title: "Master of Table Manners!", text: "Open different tables a 1000 times", usage: .tables, goal: 1000
        ),
        Achievement(
            number: 6, title: "Starting to get a hang of stuff!", text: "Enter the dictionary 50 times", usage: .dictionary,
            goal: 50
        ),
        Achievement(
            number: 7, title: "Element of Surprise!", text: "Open a random element from the random button",
            usage: .randomElements, goal: 1
        ),
        Achievement(
            number: 8, title: "Your own search engine", text: "Search 1000 times in the app", usage: .searches, goal: 1000
        ),
        Achievement(
            number: 101_001, title: "Perfect Game", text: "Get all questions correct in a game", usage: .perfectGames, goal: 1
        ),
        Achievement(number: 101_002, title: "Quiz Enthusiast", text: "Play 10 games", usage: .games, goal: 10),
        Achievement(number: 101_003, title: "Quiz Master", text: "Play 100 games", usage: .games, goal: 100),
        Achievement(number: 101_004, title: "Getting the hang of it", text: "Play 500 games", usage: .games, goal: 500),
    ]
}
