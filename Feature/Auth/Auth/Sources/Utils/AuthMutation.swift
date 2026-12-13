//
//  AuthMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine

func authMutation<Mutation>(
    _ operation: @escaping @MainActor () async -> Mutation
) -> AnyPublisher<Mutation, Never> {
    Deferred {
        Future { promise in
            Task { @MainActor in
                promise(.success(await operation()))
            }
        }
    }
    .eraseToAnyPublisher()
}

