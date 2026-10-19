// swift-tools-version: 6.0
import PackageDescription

#if TUIST
import struct ProjectDescription.PackageSettings

let packageSettings = PackageSettings(
    // Customize the product types for specific package product
    // Default is .staticFramework
    // productTypes: ["Alamofire": .framework,]
    productTypes: [:]
)
#endif

let package = Package(
    name: "BuyOrNot",
    dependencies: [
        // Swinject
        .package(url: "https://github.com/Swinject/Swinject.git", from: "2.8.0"),
        // KakaoSDKCommon, KakaoSDKAuth, KakaoSDKUser
        .package(
            url: "https://github.com/kakao/kakao-ios-sdk.git",
            revision: "5978979157a5a0521c9c56fd0156aec794caa21c"
        ),
        // GoogleSignIn
        .package(url: "https://github.com/google/GoogleSignIn-iOS", exact: "9.1.0"),
        .package(
            url: "https://github.com/firebase/firebase-ios-sdk",
            revision: "a8fbda0ea351034a581341517791927c781d8ec0"
        ),
        .package(url: "https://github.com/devxoul/Then", from: "3.0.0"),
        .package(url: "https://github.com/airbnb/lottie-spm.git", from: "4.6.0"),
        .package(url: "https://github.com/onevcat/Kingfisher.git", from: "8.0.0"),
        .package(url: "https://github.com/mixpanel/mixpanel-swift.git", from: "5.1.1"),
        .package(url: "https://github.com/SnapKit/SnapKit.git", from: "5.7.0")
    ]
)
