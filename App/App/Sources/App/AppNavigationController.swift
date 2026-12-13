//
//  AppNavigationController.swift
//  App
//
//  Created by 문종식 on 2026/10/06.
//

import Auth
import Combine
import DesignSystem
import Domain
import UIKit
import Vote

final class AppNavigationController: BNNavigationController, UINavigationControllerDelegate, CreateVoteDelegate, FeedCommentDelegate, FeedVoteDelegate {
    private let homeReactor: HomeReactor
    private var createdFeedID: Int?
    private let container: DIContainer
    private let router: Router
    private let authNavigator: AuthNavigator
    private let voteNavigator: VoteNavigator
    private let onCreateVotePresentationChanged: (Bool) -> Void
    private var cancellables = Set<AnyCancellable>()
    private var routedControllers = Set<ObjectIdentifier>()
    private var createVoteNavigationController: UINavigationController?

    init(
        container: DIContainer,
        router: Router,
        authNavigator: AuthNavigator,
        voteNavigator: VoteNavigator,
        onCreateVotePresentationChanged: @escaping (Bool) -> Void
    ) {
        self.container = container
        self.router = router
        self.authNavigator = authNavigator
        self.voteNavigator = voteNavigator
        self.onCreateVotePresentationChanged = onCreateVotePresentationChanged
        homeReactor = container.resolve(argument: HomeReactor.Argument(navigator: voteNavigator))
        let home = HomeViewController(reactor: homeReactor)
        super.init(rootViewController: home)
        setNavigationBarHidden(true, animated: false)
        delegate = self
        router.navigationEvents
            .sink { [weak self] event in self?.navigate(event) }
            .store(in: &cancellables)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        let visibleIDs = Set(viewControllers.map(ObjectIdentifier.init))
        routedControllers.formIntersection(visibleIDs)
        router.synchronizePath(count: routedControllers.count)
    }

    func didVote(result: VoteResult, optionID: Int) {
        homeReactor.send(.synchronizeVote(result, optionID))
    }

    func commentsDidChange(feedID: Int) {
        homeReactor.send(.refreshComments(feedID))
    }

    func didCreateVote(feedID: Int) {
        createdFeedID = feedID
    }

    private func navigate(_ event: Router.NavigationEvent) {
        switch event {
        case .vote(let destination):
            pushScreen(voteScreen(destination))
        case .auth(let destination):
            pushScreen(authScreen(destination))
        case .pop:
            popViewController(animated: true)
        case .popToRoot:
            popToRootViewController(animated: false)
        case .createVotePresentationChanged(let isPresented):
            updateCreateVotePresentation(isPresented)
        }
    }

    private func pushScreen(_ controller: UIViewController) {
        routedControllers.insert(ObjectIdentifier(controller))
        pushViewController(controller, animated: true)
    }

    private var onBack: () -> Void {
        { [weak router] in router?.pop() }
    }

    private func voteScreen(_ destination: VoteDestination) -> UIViewController {
        switch destination {
        case .notification:
            NotificationViewController(
                reactor: container.resolve(argument: NotificationReactor.Argument(navigator: voteNavigator)),
                onBack: onBack
            )
        case .myPage:
            MyPageViewController(
                reactor: container.resolve(argument: MyPageReactor.Argument(navigator: authNavigator)),
                onBack: onBack
            )
        case .feedDetail(let feedID):
            FeedDetailViewController(reactor: container.resolve(argument: FeedDetailReactor.Argument(feedID: feedID, delegate: self, voteDelegate: self)), onBack: onBack)
        case .feedComments(let feedID, let focusInput):
            FeedDetailViewController(reactor: container.resolve(argument: FeedDetailReactor.Argument(feedID: feedID, scrollToComments: true, focusCommentInput: focusInput, delegate: self, voteDelegate: self)), onBack: onBack)
        }
    }

    private func authScreen(_ destination: AuthDestination) -> UIViewController {
        switch destination {
        case .profileEdit:
            ProfileEditViewController(
                viewModel: ProfileEditViewModel(userRepository: container.resolve(), uploadsRepository: container.resolve()),
                photoEditor: AppProfilePhotoEditor(), onBack: onBack
            )
        case .terms:
            PolicyViewController(reactor: container.resolve(), onBack: onBack)
        case .accountSetting:
            AccountSettingViewController(
                reactor: container.resolve(argument: AccountSettingReactor.Argument(navigator: authNavigator)),
                onBack: onBack
            )
        case .deleteAccount:
            DeleteAccountViewController(
                reactor: container.resolve(argument: DeleteAccountReactor.Argument(navigator: authNavigator)),
                onBack: onBack
            )
        case .blockedAccounts:
            BlockedAccountsViewController(reactor: container.resolve(), onBack: onBack)
        }
    }

    private func updateCreateVotePresentation(_ isPresented: Bool) {
        if isPresented {
            guard createVoteNavigationController == nil else { return }
            createdFeedID = nil
            let reactor: CreateVoteReactor = container.resolve(argument: CreateVoteReactor.Argument(delegate: self))
            let controller = CreateVoteViewController(reactor: reactor) { [weak router] in
                router?.showCreateVote = false
            }
            let navigation = BNNavigationController(rootViewController: controller)
            navigation.setNavigationBarHidden(true, animated: false)
            navigation.isModalInPresentation = true
            navigation.sheetPresentationController?.detents = [.large()]
            navigation.sheetPresentationController?.preferredCornerRadius = 18
            createVoteNavigationController = navigation
            present(navigation, animated: true)
            onCreateVotePresentationChanged(true)
        } else {
            guard let navigation = createVoteNavigationController else { return }
            navigation.dismiss(animated: true) { [weak self] in
                guard let self else { return }
                createVoteNavigationController = nil
                if createdFeedID != nil {
                    createdFeedID = nil
                    homeReactor.send(.didCreateVote)
                }
                onCreateVotePresentationChanged(false)
            }
        }
    }
}
