// swift-tools-version: 6.0
import PackageDescription

// Runs data-layer tests without requiring an iOS simulator.
let package = Package(
    name: "WorkoutData",
    platforms: [.macOS(.v14), .iOS(.v17)],
    targets: [
        .target(name: "WorkoutData", path: "Gym track/Models"),
        .testTarget(name: "WorkoutDataTests", dependencies: ["WorkoutData"])
    ]
)
