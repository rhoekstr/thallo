// swift-tools-version: 6.2
import PackageDescription

/// The math behind Thallo, ported from web/engine/. No screen calls in here. macOS is listed so the tests run on a Mac without a simulator.
let package = Package(
    name: "ThalloEngine",
    platforms: [.iOS("27.0"), .macOS("27.0"), .watchOS("26.0")],
    products: [.library(name: "ThalloEngine", targets: ["ThalloEngine"])],
    targets: [
        .target(name: "ThalloEngine"),
        .testTarget(name: "ThalloEngineTests", dependencies: ["ThalloEngine"]),
    ]
)
