//
//  ModuleProject.swift
//  Manifests
//
//  Created by 문종식 on 1/26/26.
//

import ProjectDescription

public protocol ModuleProject: ModuleScheme, ModuleTarget, ModuleDependency {
    func project(
        dependencies: [TargetDependency],
        infoPlist: InfoPlist,
        entitlements: Entitlements?,
        settings: Settings?,
        hasTests: Bool,
        testDependencies: [TargetDependency],
        testInfoPlist: InfoPlist,
        testSettings: Settings?,
        schemes: [Scheme]?,
        options: Project.Options
    ) -> Project
}

extension ModuleProject {
    public func project(
        dependencies: [TargetDependency] = [],
        infoPlist: InfoPlist = .default,
        entitlements: Entitlements? = nil,
        settings: Settings? = nil,
        hasTests: Bool = false,
        testDependencies: [TargetDependency] = [],
        testInfoPlist: InfoPlist = .default,
        testSettings: Settings? = nil,
        schemes: [Scheme]? = nil,
        options: Project.Options = .options()
    ) -> Project {
        var targets = [
            target(
                dependencies: dependencies,
                infoPlist: infoPlist,
                entitlements: entitlements,
                settings: settings
            )
        ]

        if hasTests {
            targets.append(
                testTarget(
                    dependencies: [.target(name: moduleName)] + testDependencies,
                    infoPlist: testInfoPlist,
                    settings: testSettings
                )
            )
        }

        return Project(
            name: moduleName,
            options: options,
            targets: targets,
            schemes: schemes ?? [scheme],
        )
    }
}
