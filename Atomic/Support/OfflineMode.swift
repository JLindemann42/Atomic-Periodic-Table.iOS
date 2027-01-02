import AtomicCore
import ImageIO
import SwiftUI

/// Settings' "Offline Mode", as in the other apps: while it is on the app makes no request at all. Whatever the app gets
/// from the network it gets through here, and a test in AtomicCore holds it to that. A link that opens in the browser is
/// the browser's business.
enum OfflineMode {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: SettingsKey.offline) }

    /// Room for every picture. The system's own cache is small, and turns away anything as large as an element's picture.
    static func prepareCache() {
        URLCache.shared = URLCache(memoryCapacity: 16 << 20, diskCapacity: 200 << 20)
    }

    /// Ends what is under way, right after the mode was switched on.
    static func disconnect() async {
        for task in await URLSession.shared.allTasks { task.cancel() }
    }

    /// What the server answers, or an error like that of a missing connection.
    static func answer(to request: URLRequest) async throws -> (Data, URLResponse) {
        guard !isOn else { throw URLError(.notConnectedToInternet) }
        return try await URLSession.shared.data(for: request)
    }

    /// The account's requests.
    static let transport: AccountTransport = { request in
        guard !isOn else { throw URLError(.notConnectedToInternet) }
        return try await AccountClient.network(request)
    }

    /// A picture from the web, or as it was last seen when there is no connection or the mode is on.
    static func picture(at url: URL, largest: Int) async -> CGImage? {
        if !isOn, let (data, _) = try? await URLSession.shared.data(from: url) { return decode(data, largest: largest) }
        let kept = URLRequest(url: url, cachePolicy: .returnCacheDataDontLoad)
        guard let (data, _) = try? await URLSession.shared.data(for: kept) else { return nil }
        return decode(data, largest: largest)
    }

    private static func decode(_ data: Data, largest: Int) -> CGImage? {
        // A thumbnail, because those are turned the way the photo was taken.
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: largest,
        ] as [CFString: Any] as CFDictionary
        return CGImageSourceCreateWithData(data as CFData, nil).flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, options) }
    }
}

/// `AsyncImage`, but one that keeps to Offline Mode, and then still shows what was seen before.
struct WebPicture<Content: View>: View {
    private struct Wish: Equatable {
        let url: URL?
        let isOffline: Bool
    }

    let url: URL?
    @ViewBuilder let content: (AsyncImagePhase) -> Content
    @State private var phase = AsyncImagePhase.empty
    /// What `phase` shows.
    @State private var shown: URL?
    @AppStorage(SettingsKey.offline) private var isOffline = false

    var body: some View {
        // Not a Group: the content can be empty, and then there would be nothing to start the task.
        ZStack { content(phase) }
            .task(id: Wish(url: url, isOffline: isOffline)) { await load() }
    }

    private func load() async {
        guard url != shown || phase.image == nil else { return }
        phase = .empty
        shown = nil
        guard let url else { return }
        let picture = await OfflineMode.picture(at: url, largest: 2400)
        guard !Task.isCancelled else { return }
        shown = url
        if let picture {
            phase = .success(Image(decorative: picture, scale: 1))
        } else {
            phase = .failure(URLError(.resourceUnavailable))
        }
    }
}
