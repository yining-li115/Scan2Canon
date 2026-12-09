// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Scan2CanonCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [
        .library(name: "Scan2CanonCore", targets: ["Scan2CanonCore"]),
        .library(name: "Scan2CanonStorage", targets: ["Scan2CanonStorage"])
    ],
    targets: [
        .target(name: "Scan2CanonCore"),
        .target(name: "Scan2CanonStorage", dependencies: ["Scan2CanonCore"]),
        .testTarget(name: "Scan2CanonCoreTests", dependencies: ["Scan2CanonCore"]),
        .testTarget(name: "Scan2CanonStorageTests", dependencies: ["Scan2CanonStorage"])
    ]
)
