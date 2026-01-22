// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ControllerMapper",
    platforms: [
        .macOS(.v12)
    ],
    products: [
        .executable(name: "controller-mapper", targets: ["ControllerMapper"])
    ],
    targets: [
        .executableTarget(
            name: "ControllerMapper",
            dependencies: []
        )
    ]
)
