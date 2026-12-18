// swift-tools-version: 6.2

import PackageDescription

let usesStaticLlama = Context.environment["AIRTRANSLATE_STATIC_LLAMA"] == "1"
let llamaTarget: Target = usesStaticLlama
    ? .binaryTarget(name: "llama", path: "Release/build/static-llama/llama.xcframework")
    : .binaryTarget(
        name: "llama",
        url: "https://github.com/ggml-org/llama.cpp/releases/download/b12317/llama-b12317-xcframework.zip",
        checksum: "db87353dcfed41f2bd6474dd146fbd26ef0630d2f48c4e07a4b269f4646f7ec0"
    )
let staticLlamaLibraries: [LinkerSetting] = usesStaticLlama ? [
    .linkedFramework("Metal"),
    .linkedLibrary("c++")
] : []

let package = Package(
    name: "AirTranslate",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .executable(name: "AirTranslate", targets: ["AirTranslate"]),
        .executable(name: "AirTranslateUpdater", targets: ["AirTranslateUpdater"])
    ],
    dependencies: [
        .package(url: "https://github.com/Neywa-Labs/mlx-audio-swift.git", revision: "c7755e2504181a771941bb6f9f26ea79b3cdfce3"),
        .package(url: "https://github.com/huggingface/swift-huggingface.git", from: "1.0.1")
    ],
    targets: [
        llamaTarget,
        .target(name: "AirTranslateCore"),
        .target(name: "AirTranslateUpdateKit"),
        .executableTarget(name: "AirTranslateUpdater", dependencies: ["AirTranslateUpdateKit"]),
        .executableTarget(
            name: "AirTranslate",
            dependencies: [
                "AirTranslateCore", "AirTranslateUpdateKit", "llama",
                .product(name: "MLXAudioTTS", package: "mlx-audio-swift"),
                .product(name: "HuggingFace", package: "swift-huggingface")
            ],
            linkerSettings: [
                .linkedFramework("AVFAudio"),
                .linkedFramework("Accelerate"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreML"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Security"),
                .linkedFramework("Speech"),
                .linkedFramework("Translation")
            ] + staticLlamaLibraries
        ),
        .testTarget(
            name: "AirTranslateCoreTests",
            dependencies: [
                "AirTranslateCore",
                "AirTranslateUpdateKit",
                "AirTranslate"
            ],
            resources: [.copy("OCRFixtures")]
        )
    ]
)
