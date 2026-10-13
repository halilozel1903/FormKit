// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FormKit",
    platforms: [
        .iOS(.v17),
        // macOS only so `swift test` runs on CI; the views are made for iPhone and iPad.
        .macOS(.v14),
    ],
    products: [
        .library(name: "FormKit", targets: ["FormKit"]),
    ],
    targets: [
        .target(name: "FormKit"),
        .testTarget(name: "FormKitTests", dependencies: ["FormKit"]),
    ]
)
