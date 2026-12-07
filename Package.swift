// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Netmetre",
    defaultLocalization: "tr",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "NetmetreCore", targets: ["NetmetreCore"]),
    ],
    targets: [
        // Sınav tanımları, net hesabı, geri sayım ve tempo önerisi. Arayüzden bağımsız, testli.
        // Resources/exams.json, data/exams.json'ın kopyasıdır: tools/sync-data.sh ile güncellenir.
        .target(
            name: "NetmetreCore",
            resources: [.copy("Resources/exams.json")]
        ),
        .testTarget(name: "NetmetreCoreTests", dependencies: ["NetmetreCore"]),
    ]
)
