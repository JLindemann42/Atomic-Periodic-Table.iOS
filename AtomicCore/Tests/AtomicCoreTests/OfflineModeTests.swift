import XCTest

/// Offline Mode promises no request at all. It is kept by letting one file of the app reach the network, which asks for the
/// mode first; this holds the others to that.
final class OfflineModeTests: XCTestCase {
    private let app = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Atomic")

    func testOnlyOfflineModeReachesTheNetwork() throws {
        let files = try XCTUnwrap(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        XCTAssertGreaterThan(files.count, 20)
        for file in files where file.lastPathComponent != "OfflineMode.swift" {
            let code = try String(contentsOf: file, encoding: .utf8)
            for name in ["URLSession", "AsyncImage(", "NWConnection", "AccountClient.network", "Data(contentsOf: URL(string:"] {
                XCTAssertFalse(code.contains(name), "\(file.lastPathComponent) uses \(name)")
            }
        }
    }

    func testTheSpectraComeWithTheApp() throws {
        let names = try FileManager.default.contentsOfDirectory(atPath: app.appendingPathComponent("Resources/emission_lines").path)
        XCTAssertEqual(names.filter { $0.hasSuffix(".gif") }.count, 94)
    }
}
