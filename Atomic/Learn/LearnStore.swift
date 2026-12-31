import AtomicCore
import Foundation
import Observation

/// The guides and articles from the homepage, and how far each has been read. What was fetched last is kept, so
/// that everything can be read without a connection.
@MainActor @Observable
final class LearnStore {
    private static let readingKey = "learn.progress"
    /// How old the content may be before opening Learn fetches it again.
    private static let freshness: TimeInterval = 5 * 60

    private(set) var content = LearnContent([])
    private(set) var reading: LearnProgress = Saved.read(LearnStore.readingKey) ?? LearnProgress()
    private(set) var isLoading = false
    private(set) var hasFailed = false
    @ObservationIgnored private var hasReadCache = false

    /// Reads what is kept, and fetches it anew when that is old or `isForced`, but never in Offline Mode.
    func load(isForced: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        if !hasReadCache {
            hasReadCache = true
            let kept = await Task.detached(priority: .userInitiated) { LearnFiles.read().map(LearnContent.init) }.value
            if let kept { content = kept }
        }
        guard !OfflineMode.isOn else { return }
        let isComplete = !content.guides.isEmpty && !content.articles.isEmpty
        if isComplete, !isForced, let age = LearnFiles.age, age < Self.freshness { return }
        do {
            let fetched = try await Task.detached(priority: .userInitiated) {
                let pages = try await LearnFiles.fetch()
                let entries = try pages.flatMap(WordPressPosts.parse)
                // Nothing readable is a fault at the other end, and no reason to lose what is kept.
                guard !entries.isEmpty else { throw URLError(.cannotParseResponse) }
                LearnFiles.write(pages)
                return LearnContent(entries)
            }.value
            content = fetched
            hasFailed = false
        } catch {
            hasFailed = true
        }
    }

    func open(_ entry: LearnEntry, section: Int) { change { $0.open(entry.id, section: section) } }

    func finish(_ entry: LearnEntry) { change { $0.finish(entry.id) } }

    /// How far things have been read on other devices.
    func take(_ merged: AccountData) { change { $0.take(merged) } }

    private func change(_ edit: (inout LearnProgress) -> Void) {
        edit(&reading)
        Saved.write(reading, Self.readingKey)
    }
}

/// The homepage's answers as they came, one file per page.
private enum LearnFiles {
    private static let folder = URL.cachesDirectory.appending(path: "learn", directoryHint: .isDirectory)
    private static let mostPages = 10

    private static func file(_ page: Int) -> URL { folder.appending(path: "\(page).json") }

    static var age: TimeInterval? {
        let values = try? file(1).resourceValues(forKeys: [.contentModificationDateKey])
        return values?.contentModificationDate.map { -$0.timeIntervalSinceNow }
    }

    static func read() -> [LearnEntry]? {
        var entries: [LearnEntry] = []
        for page in 1...mostPages {
            guard let data = try? Data(contentsOf: file(page)) else { break }
            entries += (try? WordPressPosts.parse(data)) ?? []
        }
        return entries.isEmpty ? nil : entries
    }

    static func write(_ pages: [Data]) {
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for (index, page) in pages.enumerated() { try? page.write(to: file(index + 1), options: .atomic) }
    }

    static func fetch() async throws -> [Data] {
        let (first, count) = try await page(1)
        guard count > 1 else { return [first] }
        return try await withThrowingTaskGroup(of: (Int, Data).self) { group in
            for number in 2...min(count, mostPages) { group.addTask { (number, try await page(number).data) } }
            var pages = [1: first]
            for try await (number, data) in group { pages[number] = data }
            return pages.sorted { $0.key < $1.key }.map(\.value)
        }
    }

    private static func page(_ number: Int) async throws -> (data: Data, count: Int) {
        guard let url = WordPressPosts.url(page: number) else { throw URLError(.badURL) }
        // The files here are the cache.
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        let (data, response) = try await OfflineMode.answer(to: request)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return (data, response.value(forHTTPHeaderField: "X-WP-TotalPages").flatMap(Int.init) ?? 1)
    }
}
