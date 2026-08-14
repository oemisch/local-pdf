// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "LocalPDF",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "LocalPDFCore", targets: ["LocalPDFCore"]),
        .executable(name: "LocalPDF", targets: ["LocalPDFApp"]),
        .executable(name: "local-pdf", targets: ["LocalPDFCLI"])
    ],
    targets: [
        .target(
            name: "LocalPDFCore",
            linkerSettings: [
                .linkedFramework("PDFKit"),
                .linkedFramework("ImageIO")
            ]
        ),
        .executableTarget(
            name: "LocalPDFApp",
            dependencies: ["LocalPDFCore"],
            path: "Sources/LocalPDFApp"
        ),
        .executableTarget(
            name: "LocalPDFCLI",
            dependencies: ["LocalPDFCore"]
        ),
        .testTarget(
            name: "LocalPDFCoreTests",
            dependencies: ["LocalPDFCore"]
        )
    ]
)
