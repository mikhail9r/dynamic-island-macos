// swift-tools-version:6.0

import PackageDescription

let package = Package(
    name: "DynamicIsland",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "DynamicIsland",
            path: "Sources",
            exclude: [
                "Resources/Assets.xcassets",
                "Resources/FaceID",
                "Resources/LottieImage",
                "Resources/MediaRemoteAdapter",
                "Resources/Sounds",
                "Resources/icon-1024.png",
                "Resources/Localization/Localizable.xcstrings",
                "Resources/Localization/InfoPlist.xcstrings",
                "Application/DynamicNotch.entitlements",
                "Application/Info.plist",
            ],
            sources: [
                "Application",
                "Core",
                "Features",
                "Shared",
                "Resources/Localization/L10n.swift",
            ],
            resources: [
                .copy("Resources/MediaSourceIcons"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .unsafeFlags(["-parse-as-library"]),

                .unsafeFlags(["-default-isolation", "MainActor", "-enable-upcoming-feature", "ApproachableConcurrency"]),
            ],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreBluetooth"),
                .linkedFramework("CoreWLAN"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("IOKit"),
                .linkedFramework("Network"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("QuickLookThumbnailing"),
                .linkedFramework("ServiceManagement"),
                .linkedLibrary("sqlite3"),
            ]
        ),
    ]
)
