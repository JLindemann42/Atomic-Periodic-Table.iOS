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
    /// A screen that a menu asks for, until the window has opened it.
    var request: Route?
    #endif

    func showPro() {
        tab = .pro
        #if os(macOS)
        place = .pro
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
    private static var dataLanguage: String {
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
