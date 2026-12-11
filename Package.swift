// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AgentDeck",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "AgentDeck",
            path: "Sources/AgentDeck",
            exclude: ["Web/deck.html"]
        ),
        .testTarget(
            name: "AgentDeckTests",
            dependencies: ["AgentDeck"],
            path: "Tests/AgentDeckTests"
        ),
    ]
)
