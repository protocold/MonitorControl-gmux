// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "MonitorControlGmux",
  platforms: [
    .macOS(.v10_14),
  ],
  dependencies: [
    .package(url: "https://github.com/rnine/SimplyCoreAudio", revision: "75970285e2470f12a569cdff68ef5a75498a4646"),
    .package(url: "https://github.com/MonitorControl/MediaKeyTap", revision: "22293b608bb9e7072960a2002d77ebbbdb3ba859"),
    .package(path: "Vendor/Settings"),
    .package(path: "Vendor/KeyboardShortcuts"),
    .package(url: "https://github.com/sparkle-project/Sparkle", revision: "9042c8dbd9c6f6a1bebc2e4c4b878eac6984ddbd"),
  ],
  targets: [
    .target(
      name: "CPrivate",
      path: "Sources/CPrivate",
      publicHeadersPath: "include"
    ),
    .executableTarget(
      name: "MonitorControl",
      dependencies: [
        "CPrivate",
        .product(name: "SimplyCoreAudio", package: "SimplyCoreAudio"),
        .product(name: "MediaKeyTap", package: "MediaKeyTap"),
        .product(name: "Settings", package: "Settings"),
        .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
        .product(name: "Sparkle", package: "Sparkle"),
      ],
      path: "Sources/MonitorControl",
      swiftSettings: [
        .define("MC_SWIFT_PACKAGE"),
      ],
      linkerSettings: [
        .linkedFramework("CoreDisplay"),
        .linkedFramework("DisplayServices"),
        .linkedFramework("OSD"),
        .unsafeFlags(["-F/System/Library/PrivateFrameworks", "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
      ]
    ),
    .executableTarget(
      name: "MonitorControlHelper",
      path: "Sources/MonitorControlHelper",
      linkerSettings: [
        .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
      ]
    ),
  ],
  swiftLanguageVersions: [.v5]
)
