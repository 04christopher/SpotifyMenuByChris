// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpotifyNowPlaying",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "SpotifyNowPlaying", targets: ["SpotifyNowPlaying"]),
        .executable(name: "SpotifyWatcher", targets: ["SpotifyWatcher"])
    ],
    targets: [
        .executableTarget(
            name: "SpotifyNowPlaying",
            path: "Sources/SpotifyNowPlaying"
        ),
        .executableTarget(
            name: "SpotifyWatcher",
            path: "Sources/SpotifyWatcher"
        )
    ]
)
