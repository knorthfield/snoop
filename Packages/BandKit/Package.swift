// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BandKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "WhoopProtocol", targets: ["WhoopProtocol"]),
        .library(name: "Scoring", targets: ["Scoring"]),
    ],
    targets: [
        .target(name: "WhoopProtocol"),
        .target(name: "Scoring"),
        .testTarget(name: "WhoopProtocolTests", dependencies: ["WhoopProtocol"]),
        .testTarget(name: "ScoringTests", dependencies: ["Scoring"]),
    ]
)
