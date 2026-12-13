//
//  AppViewController.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

import Auth
import Combine
import CombineReactor
import Domain
import Splash
import SnapKit
import UIKit
import Vote

final class AppViewController: UIViewController, ReactorView {
    private(set) var reactor: AppReactor
    var cancellables = Set<AnyCancellable>()

    private let container: DIContainer
    private let router = Router()
    private var currentViewController: UIViewController?
    private var currentDestination: AppDestination?
    private var lastRouteEventId = 0
    private var lastCreateVoteDismissRequestEventId = 0

    private var authNavigator: AuthNavigator {
        AppAuthNavigator(
            router: router,
            onNavigateToLogin: { [weak self] in
                self?.reactor.send(.authSessionDidExpire)
            }
        )
    }

    private var voteNavigator: VoteNavigator {
        AppVoteNavigator(router: router)
    }

    init(reactor: AppReactor, container: DIContainer) {
        self.container = container
        self.reactor = reactor
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        bind(reactor: reactor)
        reactor.send(.viewDidLoad)
        bindNotifications()
    }

    func bind(reactor: AppReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.render(state)
            }
            .store(in: &cancellables)
    }

    func sceneDidBecomeActive() {
        reactor.send(.sceneDidBecomeActive)
        processPendingPushNavigationIfPossible()
    }

    func open(url: URL) {
        if let loginViewController = currentViewController as? LoginViewController {
            loginViewController.reactor.send(.didOpenURL(url))
        }
        reactor.send(.openURL(url))
        processPendingPushNavigationIfPossible()
    }
}

private extension AppViewController {
    func render(_ state: AppState) {
        if currentDestination != state.destination {
            transition(to: state.destination)
            currentDestination = state.destination

            if state.destination == .main {
                reactor.send(.reportAppOpenIfNeeded)
                processPendingPushNavigationIfPossible()
            }
        }

        handleCreateVoteDismissRequestIfNeeded(state.createVoteDismissRequestEvent)
        handleRouteIfNeeded(state.routeEvent)
    }

    func transition(to destination: AppDestination) {
        let viewController: UIViewController

        switch destination {
        case .splash:
            viewController = SplashViewController(
                reactor: container.resolve(
                    argument: SplashReactor.Argument(
                        delegate: reactor
                    )
                )
            )
        case .login:
            router.popToRoot()
            router.showCreateVote = false
            viewController = LoginViewController(
                reactor: container.resolve(
                    argument: LoginReactor.Argument(delegate: reactor)
                )
            )
        case .main:
            viewController = AppNavigationController(
                container: container,
                router: router,
                authNavigator: authNavigator,
                voteNavigator: voteNavigator
            ) { [weak self] isPresented in
                self?.reactor.send(.createVotePresentationChanged(isPresented: isPresented))
                if !isPresented { self?.processPendingPushNavigationIfPossible() }
            }
        }

        replaceCurrentViewController(
            with: viewController,
            transitionStyle: destination.transitionStyle
        )
    }

    func replaceCurrentViewController(
        with viewController: UIViewController,
        transitionStyle: DestinationTransitionStyle
    ) {
        UIView.performWithoutAnimation {
            addChild(viewController)
            viewController.view.isHidden = true
            view.addSubview(viewController.view)
            viewController.view.snp.makeConstraints {
                $0.edges.equalToSuperview()
            }
            view.layoutIfNeeded()
        }

        let replace = { [self] in
            if let currentViewController {
                currentViewController.dismiss(animated: false)
                currentViewController.willMove(toParent: nil)
                currentViewController.view.removeFromSuperview()
                currentViewController.removeFromParent()
            }

            viewController.view.isHidden = false
            viewController.didMove(toParent: self)
            currentViewController = viewController
        }

        guard currentViewController != nil,
              case .rootReplace(.easeInOut(let duration)) = transitionStyle else {
            replace()
            return
        }

        UIView.transition(
            with: view,
            duration: duration,
            options: [.transitionCrossDissolve, .curveEaseInOut, .beginFromCurrentState],
            animations: replace
        )
    }

    func bindNotifications() {
        NotificationCenter.default
            .publisher(for: .authSessionDidExpire)
            .sink { [weak self] _ in
                self?.reactor.send(.authSessionDidExpire)
            }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: .didReceiveRemotePushPayload)
            .sink { [weak self] _ in
                self?.reactor.send(.remotePushReceived)
            }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: .didTapRemotePushPayload)
            .sink { [weak self] notification in
                guard let userInfo = notification.userInfo else {
                    return
                }
                self?.reactor.send(.remotePushTapped(userInfo))
                self?.processPendingPushNavigationIfPossible()
            }
            .store(in: &cancellables)

        NotificationCenter.default
            .publisher(for: .cancelCreateVoteExternalNavigation)
            .sink { [weak self] _ in
                self?.reactor.send(.cancelCreateVoteExternalNavigation)
            }
            .store(in: &cancellables)
    }

    func processPendingPushNavigationIfPossible() {
        reactor.send(
            .processPendingPushNavigation(
                isCreateVotePresented: router.showCreateVote
            )
        )
    }

    func handleCreateVoteDismissRequestIfNeeded(_ event: AppRouteEvent) {
        guard lastCreateVoteDismissRequestEventId != event.id,
              let destination = event.destination else {
            return
        }

        lastCreateVoteDismissRequestEventId = event.id
        NotificationCenter.default.post(
            name: .requestCreateVoteDismissForExternalNavigation,
            object: nil,
            userInfo: destination.userInfo
        )
    }

    func handleRouteIfNeeded(_ event: AppRouteEvent) {
        guard lastRouteEventId != event.id,
              let destination = event.destination else {
            return
        }

        lastRouteEventId = event.id
        router.popToRoot()

        switch destination {
        case .home:
            return
        case .notification:
            router.navigate(to: VoteDestination.notification)
        case .createVote:
            router.showCreateVote = true
        case .feedDetail(let feedId):
            router.navigate(to: VoteDestination.feedDetail(feedId: feedId))
        }
    }
}
