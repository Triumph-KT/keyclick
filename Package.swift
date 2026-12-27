// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "KeyClick",
  platforms: [.macOS(.v12)],
  targets: [
    .target(name: "KeyClickCore"),
    .executableTarget(name: "KeyClick", dependencies: ["KeyClickCore"]),
    .testTarget(name: "KeyClickCoreTests", dependencies: ["KeyClickCore"]),
  ]
)
