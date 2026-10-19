//
//  DIContainer.swift
//  Manifests
//
//  Created by 문종식 on 1/18/26.
//

import Swinject

final class DIContainer {
    private let container = Container()
    
    init() {
        registerRepositories(container)
        registerUseCases(container)
        registerReactors(container)
    }
    
    func resolve<T>() -> T {
        container.resolve()
    }
    
    func resolve<T, A>(argument: A) -> T {
        container.resolve(argument: argument)
    }
    
    func resetLoginScope() {
        container.resetObjectScope(.login)
    }
}
