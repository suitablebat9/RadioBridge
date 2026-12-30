// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "RadioBridgeNative", platforms: [.macOS(.v13)], products: [.executable(name: "RadioBridge", targets: ["RadioBridge"]), .executable(name: "RadioProbe", targets: ["RadioProbe"])], targets: [.target(name: "RadioCore"), .executableTarget(name: "RadioBridge", dependencies: ["RadioCore"]), .executableTarget(name: "RadioProbe", dependencies: ["RadioCore"]), .testTarget(name: "RadioCoreTests", dependencies: ["RadioCore"]), .testTarget(name:"StudioTests",dependencies:["RadioCore","RadioBridge"])])
