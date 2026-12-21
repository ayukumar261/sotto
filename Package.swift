// swift-tools-version: 5.9
// SwiftPM
import PackageDescription

let package = Package(
    name: "Sotto",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Sotto", targets: ["Sotto"])
    ],
    targets: [
        // Hold the logic that needs no AppKit, such as transcription, the Fn gesture, and the waveform
        .target(name: "SottoCore"),

        // Wrap SottoCore in the AppKit and SwiftUI app
        .executableTarget(name: "Sotto", dependencies: ["SottoCore"]),

        // Test SottoCore with `swift test`
        .testTarget(name: "SottoCoreTests", dependencies: ["SottoCore"]),

        // Test the app with `swift test`, through fakes instead of the microphone, the clipboard, and Accessibility
        .testTarget(name: "SottoTests", dependencies: ["Sotto", "SottoCore"]),
    ]
)
