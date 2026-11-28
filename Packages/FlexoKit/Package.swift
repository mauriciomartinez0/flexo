// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "FlexoKit",
    defaultLocalization: "es",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "FlexoKit", targets: ["FlexoKit"])],
    targets: [
        .target(name: "FlexoKit", resources: [.copy("Resources/stretches.json")]),
        .testTarget(name: "FlexoKitTests", dependencies: ["FlexoKit"]),
    ]
)
