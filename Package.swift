// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OCRCore",
    platforms: [.macOS(.v12), .iOS(.v16)],
    products: [.library(name: "OCRCore", targets: ["OCRCore"])],
    targets: [
        .target(name: "OCRCore", path: "Sources/OCRCore"),
        .testTarget(name: "OCRCoreTests", dependencies: ["OCRCore"], path: "Tests/OCRCoreTests")
    ]
)
