// swift-tools-version: 6.0
//
// SsskareKit: logikken i Skipp Skipp Skare som kan testes uten app.
// Bare Foundation, så testene kjører med `swift test` på Mac (og Linux).
// SwiftData-modellene og UI ligger i appen (mappen App/ i repoet).

import PackageDescription

let package = Package(
    name: "SsskareKit",
    // Lavere enn appen (iOS 27) med vilje: da kan testene kjøres på hvilken
    // som helst nyere Mac uten simulator.
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "SsskareKit", targets: ["SsskareKit"])
    ],
    targets: [
        .target(name: "SsskareKit"),
        .testTarget(
            name: "SsskareKitTests",
            dependencies: ["SsskareKit"],
            resources: [.copy("Fixtures")]
        )
    ]
)
