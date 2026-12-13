//
//  Project.swift
//  Manifests
//
//  Created by 문종식 on 2026/09/25.
//

import ProjectDescription
import ProjectDescriptionHelpers

let project = Module.sharedStore.project(
    dependencies: [
        Module.domain.toDependency
    ]
)
