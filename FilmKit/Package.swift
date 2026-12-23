// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FilmKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FilmKit", targets: ["FilmKit"]),
        .executable(name: "filmlab", targets: ["filmlab"]),
    ],
    targets: [
        .target(
            name: "FilmKit",
            resources: [
                .process("Shaders"),
                .copy("Library"),
            ]
        ),
        .executableTarget(name: "filmlab", dependencies: ["FilmKit"]),
        .testTarget(name: "FilmKitTests", dependencies: ["FilmKit"]),
    ]
)
