// swift-tools-version: 6.4

import PackageDescription

let settings: [SwiftSetting] = [.enableUpcomingFeature("ApproachableConcurrency")]

let package = Package(
  name: "PrintStudio",
  platforms: [.macOS(.v26)],
  products: [.library(name: "PrintStudio", targets: ["PrintStudio"])],
  targets: [
    .target(name: "PrintStudio", swiftSettings: settings),
    .executableTarget(name: "KioskDemo", dependencies: ["PrintStudio"], swiftSettings: settings),
    .testTarget(name: "PrintStudioTests", dependencies: ["PrintStudio"], swiftSettings: settings),
  ]
)
