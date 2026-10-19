//
//  Project.swift
//  Manifests
//
//  Created by 문종식 on 1/18/26.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = Project(
    name: Module.designSystem.moduleName,
    targets: [
        .target(
            name: Module.designSystem.moduleName,
            destinations: .iOS,
            product: .staticFramework,
            bundleId: "\(ProjectEnvironment.bundleIdPrefix).designsystem",
            deploymentTargets: ProjectEnvironment.deploymentTarget,
            infoPlist: .extendingDefault(
                with: [
                    "UIAppFonts": .array(
                        [
                            .string("Pretendard-Bold.otf"),
                            .string("Pretendard-SemiBold.otf"),
                            .string("Pretendard-Regular.otf"),
                            .string("Pretendard-Medium.otf"),
                        ]
                    ),
                ]
            ),
            sources: ["DesignSystem/Sources/**"],
            resources: ["DesignSystem/Resources/**"],
            dependencies: [
                Module.core.toDependency,
                .external(name: "Then"),
                .external(name: "Kingfisher"),
                .external(name: "Lottie"),
                .external(name: "SnapKit"),
            ]
        )
    ],
    schemes: [
        .scheme(
            name: Module.designSystem.moduleName,
            shared: true,
            buildAction: .buildAction(
                targets: [
                    .target(Module.designSystem.moduleName)
                ]
            )
        )
    ]
)
