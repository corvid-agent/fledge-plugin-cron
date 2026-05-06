// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "fledge-plugin-cron",
    targets: [
        .target(name: "CronLib", path: "Sources/CronLib"),
        .executableTarget(name: "fledge-cron", dependencies: ["CronLib"], path: "Sources", exclude: ["CronLib"]),
        .testTarget(name: "CronTests", dependencies: ["CronLib"], path: "Tests"),
    ]
)
