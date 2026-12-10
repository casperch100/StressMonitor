// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StressMonitorMVP",
    defaultLocalization: "zh-Hant",
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        .library(name: "StressUI", targets: ["StressUI"]),
        .library(name: "StressWatchUI", targets: ["StressWatchUI"]),
        .executable(name: "MVPChecks", targets: ["MVPChecks"]),
        .executable(name: "MVPUnitChecks", targets: ["MVPUnitChecks"]),
        .executable(name: "StressMonitorPreview", targets: ["StressMonitorPreview"]),
    ],
    targets: [
        .target(name: "StressDomain"),
        .target(name: "StressApplication", dependencies: ["StressDomain"]),
        .target(name: "StressInfrastructure", dependencies: ["StressApplication", "StressDomain"]),
        .target(name: "StressPresentation", dependencies: ["StressDomain"]),
        .target(name: "StressUI", dependencies: ["StressApplication", "StressDomain", "StressInfrastructure", "StressPresentation"]),
        .target(name: "StressWatchUI", dependencies: ["StressApplication", "StressInfrastructure", "StressDomain", "StressPresentation"]),
        // Prototype only. Not referenced by the app targets; sample data, no HealthKit, no storage.
        .target(name: "StressPrototype", dependencies: ["StressDomain", "StressPresentation"]),
        .executableTarget(name: "PrototypeRender", dependencies: ["StressPrototype", "StressDomain"]),
        .executableTarget(name: "MVPChecks", dependencies: ["StressDomain", "StressApplication", "StressInfrastructure", "StressPresentation"]),
        .executableTarget(name: "MVPUnitChecks", dependencies: ["StressDomain"]),
        .executableTarget(
            name: "StressMonitorPreview", dependencies: ["StressUI"],
            path: "iPhone", exclude: ["Info.plist", "StressMonitor.entitlements", "PrivacyInfo.xcprivacy"]
        ),
    ]
)
