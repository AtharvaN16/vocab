// swift-tools-version: 6.2
import PackageDescription
let flags: [SwiftSetting] = [.defaultIsolation(MainActor.self), .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
  .enableUpcomingFeature("InferIsolatedConformances"), .enableUpcomingFeature("GlobalActorIsolatedTypesUsability"),
  .enableUpcomingFeature("InferSendableFromCaptures"), .enableUpcomingFeature("DisableOutwardActorInference")]
let package = Package(name: "Vocab", platforms: [.iOS(.v26), .macCatalyst(.v26)],
  products: [.library(name: "Vocab", targets: ["Vocab"])],
  targets: [
    .target(name: "Vocab", resources: [.process("Assets.xcassets"), .copy("DailyWords.json")], swiftSettings: flags),
    .testTarget(name: "VocabTests", dependencies: ["Vocab"], swiftSettings: flags)])
