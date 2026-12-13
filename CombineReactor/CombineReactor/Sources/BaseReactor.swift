//
//  BaseReactor.swift
//  CombineReactor
//
//  Created by 문종식 on 2026/09/25.
//

import Combine
import Foundation

open class BaseReactor<Action, Mutation, State>: Reactor {
    public let initialState: State

    public var currentState: State {
        stateSubject.value
    }

    public var state: AnyPublisher<State, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    private let actionSubject = PassthroughSubject<Action, Never>()
    private let stateSubject: CurrentValueSubject<State, Never>
    private var cancellables = Set<AnyCancellable>()

    public init(initialState: State) {
        self.initialState = initialState
        self.stateSubject = CurrentValueSubject(initialState)

        bindAction()
    }

    public func send(_ action: Action) {
        actionSubject.send(action)
    }

    open func mutate(action: Action) -> AnyPublisher<Mutation, Never> {
        Empty().eraseToAnyPublisher()
    }

    open func reduce(state: State, mutation: Mutation) -> State {
        state
    }

    private func bindAction() {
        actionSubject
            .flatMap { [weak self] action -> AnyPublisher<Mutation, Never> in
                guard let self else {
                    return Empty().eraseToAnyPublisher()
                }
                return self.mutate(action: action)
            }
            .scan(initialState) { [weak self] state, mutation in
                guard let self else {
                    return state
                }
                return self.reduce(state: state, mutation: mutation)
            }
            .sink { [weak self] newState in
                self?.stateSubject.send(newState)
            }
            .store(in: &cancellables)
    }
}
