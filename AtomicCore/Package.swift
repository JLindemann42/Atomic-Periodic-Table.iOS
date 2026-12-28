// swift-tools-version: 5.9
import PackageDescription

// Everything that is not a screen: element data, reference tables, chemistry, Ask Atomic. It imports Foundation and
// JavaScriptCore only, so `swift test` runs it without a simulator.
let package = Package(
    name: "AtomicCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "AtomicCore", targets: ["AtomicCore"]),
    ],
    targets: [
        .target(name: "AtomicCore", resources: [.process("Resources")]),
        .testTarget(name: "AtomicCoreTests", dependencies: ["AtomicCore"], exclude: ["ask-atomic-answers.json"]),
    ]
)
