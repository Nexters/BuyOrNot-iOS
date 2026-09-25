//
//  Reactor.swift
//  CombineReactor
//
//  Created by 문종식 on 2026/09/25.
//

import Combine

public protocol Reactor: AnyObject {
    associatedtype Action
    associatedtype Mutation
    associatedtype State

    var initialState: State { get }
    var currentState: State { get }
    var state: AnyPublisher<State, Never> { get }

    func send(_ action: Action)
    func mutate(action: Action) -> AnyPublisher<Mutation, Never>
    func reduce(state: State, mutation: Mutation) -> State
}
