//
//  Router.swift
//  App
//
//  Created by 이조은 on 2/14/26.
//

import Combine

class Router {
    private enum Route {
        case vote(VoteDestination)
        case auth(AuthDestination)
    }

    private var path: [Route] = []
    var showCreateVote: Bool = false {
        didSet {
            guard showCreateVote != oldValue else { return }
            navigationSubject.send(.createVotePresentationChanged(showCreateVote))
        }
    }
    private let navigationSubject = PassthroughSubject<NavigationEvent, Never>()

    var navigationEvents: AnyPublisher<NavigationEvent, Never> {
        navigationSubject.eraseToAnyPublisher()
    }

    enum NavigationEvent {
        case vote(VoteDestination)
        case auth(AuthDestination)
        case pop
        case popToRoot
        case createVotePresentationChanged(Bool)
    }

    func navigate(to destination: VoteDestination) {
        path.append(.vote(destination))
        navigationSubject.send(.vote(destination))
    }

    func navigate(to destination: AuthDestination) {
        path.append(.auth(destination))
        navigationSubject.send(.auth(destination))
    }

    func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
        navigationSubject.send(.pop)
    }

    func popToRoot() {
        path.removeAll()
        navigationSubject.send(.popToRoot)
    }
    func synchronizePath(count: Int) {
        guard path.count > count else { return }
        path.removeLast(path.count - count)
    }
}
