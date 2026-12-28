import SwiftUI

/// What the statistics and the achievements count, each kept as a number in the settings.
enum Usage: String {
    case elements, calculations, searches, tables, dictionary, randomElements, games, perfectGames

    var key: String { "usage.\(rawValue)" }

    static func count(_ usage: Usage) {
        UserDefaults.standard.set(UserDefaults.standard.integer(forKey: usage.key) + 1, forKey: usage.key)
    }
}

/// The achievements are the other apps', whose texts are in English in every language.
struct Achievement: Identifiable {
    let title: String
    let text: String
    let usage: Usage
    let goal: Int

    var id: String { title }

    static let all = [
        Achievement(title: "It's a start!", text: "Open information about elements 10 times", usage: .elements, goal: 10),
        Achievement(
            title: "Chemical Junior Certified!", text: "Open information about elements 100 times", usage: .elements, goal: 100
        ),
        Achievement(
            title: "Chemical Professional Certified!", text: "Open information about elements 1000 times", usage: .elements,
            goal: 1000
        ),
        Achievement(
            title: "Chemical Obsession Certified!", text: "Open information about elements 10000 times", usage: .elements,
            goal: 10000
        ),
        Achievement(title: "Master of Table Manners!", text: "Open different tables a 1000 times", usage: .tables, goal: 1000),
        Achievement(title: "Starting to get a hang of stuff!", text: "Enter the dictionary 50 times", usage: .dictionary, goal: 50),
        Achievement(
            title: "Element of Surprise!", text: "Open a random element from the random button", usage: .randomElements, goal: 1
        ),
        Achievement(title: "Your own search engine", text: "Search 1000 times in the app", usage: .searches, goal: 1000),
        Achievement(title: "Perfect Game", text: "Get all questions correct in a game", usage: .perfectGames, goal: 1),
        Achievement(title: "Quiz Enthusiast", text: "Play 10 games", usage: .games, goal: 10),
        Achievement(title: "Quiz Master", text: "Play 100 games", usage: .games, goal: 100),
        Achievement(title: "Getting the hang of it", text: "Play 500 games", usage: .games, goal: 500),
    ]
}
