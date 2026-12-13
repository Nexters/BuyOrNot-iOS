//
//  VoteEffect.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Combine
import Foundation

// 결과를 구독한 뒤 작업을 시작하고, 취소 시 해당 작업도 취소합니다.
enum VoteEffect {
    static func run<Mutation>(
        _ operation: @escaping @MainActor () async -> [Mutation]
    ) -> AnyPublisher<Mutation, Never> {
        Deferred {
            var task: Task<Void, Never>?
            return Future<[Mutation], Never> { promise in
                task = Task { @MainActor in
                    let mutations = await operation()
                    guard !Task.isCancelled else { return }
                    promise(.success(mutations))
                }
            }
            .handleEvents(receiveCancel: { task?.cancel() })
            .flatMap { $0.publisher }
            .eraseToAnyPublisher()
        }
        .eraseToAnyPublisher()
    }
}
