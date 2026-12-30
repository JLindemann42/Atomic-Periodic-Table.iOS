import AtomicCore
import Foundation
import Observation

/// The element data in the app's language, and the selected tab.
@MainActor @Observable
final class AppModel {
    enum State {
        case loading
        case ready(ElementTable)
        case failed(String)
    }

    private(set) var state = State.loading
    var tab = MainTab.home
    #if os(macOS)
    var place = MacPlace.home
    #endif
    /// A screen that the chat or a menu asks for, until the stack in front has opened it.
    var request: Route?
    /// The equation that the balancer is to open with.
    var equation: String?

    /// Whether a widget asks for the games, until Learn has shown them.
    var wantsGames = false
    /// The game that a widget asks for, by its key, until Learn has started it.
    var wantedGame: String?

    /// What a tap on a widget opens.
    func open(_ link: WidgetLink, chat: ChatStore) {
        if case .ask(let question) = link { return chat.open(asking: question) }
        // On a phone the chat would cover it.
        chat.leave()
        switch link {
        case .element(let key): request = .element(key)
        case .molarMass: request = .tool(.calculator)
        case .table: showHome()
        case .games:
            wantsGames = true
            showLearn()
        case .game(let key):
            wantedGame = key
            showLearn()
        case .learn: showLearn()
        case .entry(let id): request = .entry(id)
        case .ask: break
        }
    }

    func showHome() {
        tab = .home
        #if os(macOS)
        place = .home
        #endif
    }

    func showPro() {
        tab = .pro
        #if os(macOS)
        place = .pro
        #endif
    }

    func showLearn() {
        tab = .learn
        #if os(macOS)
        place = .learn
        #endif
    }

    func load() async {
        if case .ready = state { return }
        let language = AppModel.dataLanguage
        // About a megabyte of JSON per language, so not on the main thread.
        let result = await Task.detached(priority: .userInitiated) {
            Result {
                try ElementTable(
                    localized: language == "en" ? nil : AppModel.elementFile(language),
                    english: AppModel.elementFile("en")
                )
            }
        }.value
        switch result {
        case .success(let table): state = .ready(table)
        case .failure(let error): state = .failed(error.localizedDescription)
        }
    }

    /// The language iOS shows the app in, by the shared files' names: "pt-BR" is "pt", "zh-Hans" is "zh".
    static var dataLanguage: String {
        let shown = Bundle.main.preferredLocalizations.first ?? "en"
        return shown.split(separator: "-").first.map(String.init) ?? "en"
    }

    private nonisolated static func elementFile(_ language: String) throws -> Data {
        guard let url = Bundle.main.url(
            forResource: "elements_\(language)", withExtension: "json", subdirectory: "elements"
        ) else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: url)
    }
}
