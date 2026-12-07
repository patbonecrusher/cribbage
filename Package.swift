// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Cribbage",
    platforms: [.macOS("15.0"), .iOS("18.0")],
    products: [
        // Cards, scoring, the match and the bot. Used by the iPhone app, which is built from App/project.yml.
        .library(name: "CribbageCore", targets: ["CribbageCore"]),
    ],
    targets: [
        .target(name: "CribbageCore", path: "Sources/CribbageCore"),
        .executableTarget(name: "MakeIcon", path: "Tools/MakeIcon"),
        .testTarget(name: "CribbageCoreTests", dependencies: ["CribbageCore"], path: "Tests/CribbageCoreTests"),
    ]
)
