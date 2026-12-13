//
//  Project.swift
//  Manifests
//
//  Created by 문종식 on 1/18/26.
//

import ProjectDescription
import ProjectDescriptionHelpers

let voteDependencies: [TargetDependency] = [
        Module.combineReactor.toDependency,
        Module.core.toDependency,
        Module.domain.toDependency,
        Module.designSystem.toDependency,
        Module.sharedStore.toDependency,
        Module.Feature.auth.toDependency,
        .external(name: "Kingfisher"),
        .external(name: "SnapKit"),
]

let voteInfoPlist: InfoPlist = .extendingDefault(
        with: [
            "NSPhotoLibraryAddUsageDescription":
                "투표 등록 시 사진을 등록하기 위해서 앨범 접근 권한이 필요합니다.",
            "NSPhotoLibraryUsageDescription":
                "투표 등록 시 사진을 등록하기 위해서 앨범 접근 권한이 필요합니다.",
            "NSCameraUsageDescription":
                "투표 등록 시 사진을 촬영하기 위해서 카메라 접근 권한이 필요합니다.",
        ]
)

let project = Project(
    name: Module.Feature.vote.moduleName,
    targets: [
        Module.Feature.vote.target(dependencies: voteDependencies, infoPlist: voteInfoPlist),
        .target(
            name: "VoteTestHost",
            destinations: .iOS,
            product: .app,
            bundleId: "\(ProjectEnvironment.bundleIdPrefix).voteTestHost",
            deploymentTargets: ProjectEnvironment.deploymentTarget,
            infoPlist: .extendingDefault(with: ["UILaunchScreen": .dictionary([:])]),
            sources: ["Vote/TestHost/**"]
        ),
        Module.Feature.vote.testTarget(
            dependencies: [.target(name: Module.Feature.vote.moduleName), .target(name: "VoteTestHost"), Module.service.toDependency],
            settings: .settings(base: [
                "TEST_HOST": "$(BUILT_PRODUCTS_DIR)/VoteTestHost.app/VoteTestHost",
                "BUNDLE_LOADER": "$(TEST_HOST)"
            ])
        )
    ],
    schemes: [Module.Feature.vote.scheme, .scheme(
        name: "VoteTests",
        shared: true,
        buildAction: .buildAction(targets: [.target("VoteTests")]),
        testAction: .targets([.testableTarget(target: .target("VoteTests"))])
    )]
)
