// swift-tools-version: 6.0

import PackageDescription

// Proyecto para xtool (compilar e instalar en el iPhone desde Linux).
// xtool convierte la biblioteca "Flexo" en la app; project.yml sigue sirviendo para Xcode.
let package = Package(
    name: "Flexo",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "Flexo", targets: ["Flexo"]),
    ],
    dependencies: [
        .package(path: "Packages/FlexoKit"),
    ],
    targets: [
        .target(
            name: "Flexo",
            dependencies: [.product(name: "FlexoKit", package: "FlexoKit")],
            path: "App/Sources",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
