//
//  Reactor.swift
//  CombineReactor
//
//  Created by 문종식 on 2026/09/25.
//

import Combine

/// Action을 받아 Mutation으로 변환하고 State를 갱신하는 반응형 상태 관리자입니다.
public protocol Reactor: AnyObject {
    /// 사용자 입력이나 화면 이벤트를 표현합니다.
    associatedtype Action
    /// Action 처리 결과로 State 변경에 필요한 중간 이벤트를 표현합니다.
    associatedtype Mutation
    /// 화면이 렌더링할 현재 상태를 표현합니다.
    associatedtype State

    var initialState: State { get }
    var currentState: State { get }
    var state: AnyPublisher<State, Never> { get }

    func send(_ action: Action)
    func mutate(action: Action) -> AnyPublisher<Mutation, Never>
    func reduce(state: State, mutation: Mutation) -> State
}
