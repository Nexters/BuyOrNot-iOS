//
//  ModuleTarget.swift
//  Manifests
//
//  Created by 문종식 on 1/25/26.
//

import ProjectDescription

public protocol ModuleTarget: ModuleName {
    func target(
        dependencies: [TargetDependency],
        infoPlist: InfoPlist,
        entitlements: Entitlements?,
        settings: Settings?
    ) -> Target
    
    func testTarget(
        dependencies: [TargetDependency],
        infoPlist: InfoPlist,
        settings: Settings?
    ) -> Target
    
    var product: Product { get }
}

public extension ModuleTarget {
    private var bundleId: String {
        var result = ProjectEnvironment.bundleIdPrefix
        if product == .staticFramework {
            result += ".\(moduleName.lowercased())"
        }
        return result
    }

    private var testBundleId: String {
        "\(ProjectEnvironment.bundleIdPrefix).\(moduleName.lowercased())Tests"
    }
    
    func target(
        dependencies: [TargetDependency],
        infoPlist: InfoPlist,
        entitlements: Entitlements? = nil,
        settings: Settings? = nil
    ) -> Target {
        .target(
            name: moduleName,
            destinations: .iOS,
            product: product,
            bundleId: bundleId,
            deploymentTargets: ProjectEnvironment.deploymentTarget,
            infoPlist: infoPlist,
            sources: ["\(moduleName)/Sources/**"],
            resources: ["\(moduleName)/Resources/**"],
            entitlements: entitlements,
            dependencies: dependencies,
            settings: settings,
        )
    }

    func testTarget(
        dependencies: [TargetDependency],
        infoPlist: InfoPlist = .default,
        settings: Settings? = nil
    ) -> Target {
        .target(
            name: "\(moduleName)Tests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: testBundleId,
            deploymentTargets: ProjectEnvironment.deploymentTarget,
            infoPlist: infoPlist,
            sources: ["\(moduleName)/Tests/**"],
            dependencies: dependencies,
            settings: settings,
        )
    }
}
