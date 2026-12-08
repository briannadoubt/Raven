// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "UniversalTodo",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.executable(name: "App", targets: ["UniversalTodo"])],
    dependencies: [
        .package(name: "Raven", path: "../.."),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit.git", exact: "0.62.0"),
    ],
    targets: [
        .executableTarget(
            name: "UniversalTodo",
            dependencies: [.product(name: "Raven", package: "Raven", condition: .when(platforms: [.wasi]))],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-z", "-Xlinker", "stack-size=1048576", "-Xlinker", "--export-if-defined=main", "-Xlinker", "--export-if-defined=__main_argc_argv"], .when(platforms: [.wasi])),
                .unsafeFlags(["-Xlinker", "--strip-all", "-Xlinker", "--keep-section=producers", "-Xlinker", "--keep-section=target_features"], .when(platforms: [.wasi], configuration: .release)),
            ]
        )
    ]
)
