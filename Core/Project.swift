//
//  Project.swift
//  Manifests
//
//  Created by 문종식 on 1/18/26.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = Module.core.project(
    dependencies: [
        .external(name: "Then"),
        .external(name: "Mixpanel"),
    ],
    hasTests: true
)
