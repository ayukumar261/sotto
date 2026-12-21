// swift-tools-version: 5.9
// SwiftPM
import PackageDescription

let package = Package(
    name: "Sotto",
    platforms: [.macOS(.v13)],
    targets: [
        // Hold the logic that needs no AppKit, such as transcription, the Fn gesture, and the waveform
        .target(name: "SottoCore"),

        // Test SottoCore with `swift test`
        .testTarget(name: "SottoCoreTests", dependencies: ["SottoCore"]),
    ]
)
