// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Cloudie",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure logic (models, formatting, providers): UI-free so it is unit-testable.
        .target(name: "CloudieCore"),
        // SwiftUI views and stores. A library so previews can be rendered to PNG headlessly.
        .target(name: "CloudieUI", dependencies: ["CloudieCore"]),
        .executableTarget(name: "Cloudie", dependencies: ["CloudieUI", "CloudieCore"]),
        // Widget extension. SwiftPM has no extension product, so it is built as an executable whose
        // entry point is the extension host's; Scripts/build-app.sh wraps it in an .appex.
        .executableTarget(name: "CloudieWidget", dependencies: ["CloudieUI", "CloudieCore"],
                          linkerSettings: [.unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])]),
        // Dev tool: renders the popover in several states to PNG files for visual review.
        .executableTarget(name: "PreviewRender", dependencies: ["CloudieUI", "CloudieCore"]),
        .testTarget(name: "CloudieCoreTests", dependencies: ["CloudieCore"]),
        .testTarget(name: "CloudieUITests", dependencies: ["CloudieUI", "CloudieCore"]),
    ]
)
