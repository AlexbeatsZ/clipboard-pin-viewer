// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClipboardPinViewer",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "ClipboardPinViewer", resources: [.copy("Resources/math")],
                          swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "ClipboardPinViewerTests", dependencies: ["ClipboardPinViewer"],
                    swiftSettings: [.swiftLanguageMode(.v5)])
    ]
)
