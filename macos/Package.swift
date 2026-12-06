// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SigmaOSVMHelper",
    platforms: [.macOS("15.0")],
    products: [
        .executable(name: "sigmaos-vm-helper", targets: ["SigmaOSVMHelper"]),
        .library(name: "TrySigmaOSKitClient", targets: ["TrySigmaOSKitClient"]),
    ],
    targets: [
        .target(name: "TrySigmaOSKitClient", swiftSettings: [.swiftLanguageMode(.v6)]),
        .executableTarget(name: "SigmaOSVMHelper", dependencies: ["TrySigmaOSKitClient"]),
        .testTarget(name: "SigmaOSVMHelperTests", dependencies: ["SigmaOSVMHelper", "TrySigmaOSKitClient"]),
    ],
    swiftLanguageModes: [.v5]
)
