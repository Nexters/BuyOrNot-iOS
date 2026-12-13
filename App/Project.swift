//
//  Project.swift
//  Manifests
//
//  Created by 문종식 on 1/18/26.
//

import ProjectDescription
import ProjectDescriptionHelpers

let version = "0.3.2"
let build = 0

let project = Module.app.project(
    dependencies: [
        Module.core.toDependency,
        Module.combineReactor.toDependency,
        Module.sharedStore.toDependency,
        Module.designSystem.toDependency,
        Module.Feature.splash.toDependency,
        Module.Feature.auth.toDependency,
        Module.Feature.vote.toDependency,
        Module.service.toDependency,
        .external(name: "Swinject"),
        .external(name: "KakaoSDKAuth"),
        .external(name: "FirebaseMessaging"),
        .external(name: "FirebaseRemoteConfig"),
        .external(name: "SnapKit"),
    ],
    infoPlist: .extendingDefault(
        with: getAppInfoPlistValues()
    ),
    entitlements: "App/App.entitlements",
    settings: .settings(
        base: [
            "INFOPLIST_KEY_CFBundleDisplayName": "살까말까",
            "OTHER_LDFLAGS": ["$(inherited)", "-ObjC"],
            "MARKETING_VERSION": .string(version),
            "CURRENT_PROJECT_VERSION": .string(build.description),
        ],
        configurations: [
            .debug(
                name: .debug,
                xcconfig: .relativeToManifest("Config/Debug.xcconfig")
            ),
            .release(
                name: .release,
                xcconfig: .relativeToManifest("Config/Release.xcconfig")
            ),
        ]
    ),
    schemes: [
        appScheme(name: "App-Debug", configuration: .debug),
        appScheme(name: "App-Release", configuration: .release),
    ],
    options: .options(automaticSchemesOptions: .disabled)
)

private func appScheme(name: String, configuration: ConfigurationName) -> Scheme {
    let target = TargetReference.target(Module.app.moduleName)
    return .scheme(
        name: name,
        shared: true,
        buildAction: .buildAction(targets: [target]),
        testAction: .targets([], configuration: configuration),
        runAction: .runAction(configuration: configuration, executable: target),
        archiveAction: .archiveAction(configuration: configuration),
        profileAction: .profileAction(configuration: configuration),
        analyzeAction: .analyzeAction(configuration: configuration)
    )
}

private func getAppInfoPlistValues() -> [String: Plist.Value] {
    var values: [String: Plist.Value] = [
        "CFBundleShortVersionString": .string(version),
        "CFBundleVersion": .string(build.description),
        "ITSAppUsesNonExemptEncryption": .boolean(false),
        "UISupportedInterfaceOrientations": [
            "UIInterfaceOrientationPortrait",
        ],
        "UISupportedInterfaceOrientations~ipad": [
            "UIInterfaceOrientationPortrait",
        ],
        "UILaunchScreen": .dictionary(
            ["UILaunchScreen": .dictionary([:])]
        ),
        "UILaunchStoryboardName": "LaunchScreen",
        "CFBundleDisplayName":
            "살까말까",
        "UIUserInterfaceStyle":
            "Light",
        "UIApplicationSceneManifest": .dictionary([
            "UIApplicationSupportsMultipleScenes": .boolean(false),
            "UISceneConfigurations": .dictionary([
                "UIWindowSceneSessionRoleApplication": .array([
                    .dictionary([
                        "UISceneConfigurationName": .string("Default Configuration"),
                        "UISceneDelegateClassName": .string("$(PRODUCT_MODULE_NAME).SceneDelegate"),
                    ]),
                ]),
            ]),
        ]),
        "NSPhotoLibraryAddUsageDescription":
            "투표 등록 시 사진을 등록하기 위해서 앨범 접근 권한이 필요합니다.",
        "NSPhotoLibraryUsageDescription":
            "투표 등록 시 사진을 등록하기 위해서 앨범 접근 권한이 필요합니다.",
        "NSCameraUsageDescription":
            "투표 등록 시 사진을 촬영하기 위해서 카메라 접근 권한이 필요합니다.",
        "LSApplicationQueriesSchemes": .array([
            "kakaokompassauth",
            "kakaolink",
            "kakaoplus",
            "kakaotalk",
        ]),
        "CFBundleURLTypes": .array([
            .dictionary([
                "CFBundleURLSchemes": .array([
                    .string("kakao$KAKAO_NATIVE_APP_KEY"),
                ]),
            ]),
            .dictionary([
                "CFBundleURLSchemes": .array([
                    .string("$REVERSED_CLIENT_ID"),
                ]),
            ]),
            .dictionary([
                "CFBundleURLSchemes": .array([
                    .string("buy-or-not"),
                ]),
            ]),
        ]),
    ]
    
    let xcconfigInfo: [String: Plist.Value] = [
        "CLIENT_ID":
            "$(CLIENT_ID)",
        "REVERSED_CLIENT_ID":
            "$(REVERSED_CLIENT_ID)",
        "BUNDLE_ID":
            "$(BUNDLE_ID)",
        "KAKAO_NATIVE_APP_KEY":
            "$(KAKAO_NATIVE_APP_KEY)",
        "BASE_URL":
            "$(BASE_URL)",
        "DEV_BASE_URL":
            "$(DEV_BASE_URL)",
        "SERVICE_TERMS_URL":
            "$(SERVICE_TERMS_URL)",
        "PRIVACY_POLICY_URL":
            "$(PRIVACY_POLICY_URL)",
        "USER_FEEDBACK_URL":
            "$(USER_FEEDBACK_URL)",
        "APP_STORE_URL":
            "$(APP_STORE_URL)",
        "MIXPANEL_TOKEN":
            "$(MIXPANEL_TOKEN)",
    ]

    for (key, value) in xcconfigInfo {
        values[key] = value
    }
    return values
}
