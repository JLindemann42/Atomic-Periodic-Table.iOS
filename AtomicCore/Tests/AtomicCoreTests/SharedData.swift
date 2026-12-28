import XCTest
@testable import AtomicCore

/// The shared-data submodule, read from the repository. A missing one fails the tests rather than skipping them.
enum SharedData {
    static let languages = ["af", "de", "en", "es", "fil", "fr", "hi", "it", "pt", "sv", "ur", "zh"]

    static func file(_ path: String) throws -> Data {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: repository.appendingPathComponent("shared").appendingPathComponent(path))
    }

    static func table(_ language: String) throws -> ElementTable {
        try ElementTable(localized: file("elements/elements_\(language).json"), english: file("elements/elements_en.json"))
    }

    static let english = Result { try table("en") }
}
