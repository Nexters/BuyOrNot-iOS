//
//  Project.swift
//  Manifests
//
//  Created by 이조은 on 2/14/26.
//

import ProjectDescription
import ProjectDescriptionHelpers

var splashTarget = Module.Feature.splash.target(
    dependencies: [
        Module.combineReactor.toDependency,
        Module.core.toDependency,
        Module.domain.toDependency,
        Module.designSystem.toDependency,
        .external(name: "SnapKit"),
    ],
    infoPlist: .default
)
splashTarget.resources = nil

let project = Project(
    name: Module.Feature.splash.moduleName,
    targets: [splashTarget],
    schemes: [Module.Feature.splash.scheme]
)
