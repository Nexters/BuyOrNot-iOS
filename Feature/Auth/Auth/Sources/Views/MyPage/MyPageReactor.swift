//
//  MyPageReactor.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import Foundation

public final class MyPageReactor: BaseReactor<MyPageAction, MyPageMutation, MyPageState> {
    private let userRepository: UserRepository
    private let navigator: AuthNavigator

    public init(userRepository: UserRepository, argument: Argument) {
        self.userRepository = userRepository
        self.navigator = argument.navigator
        var state = MyPageState()
        state.user = userRepository.getCachedUser()
        super.init(initialState: state)
    }

    public override func mutate(action: MyPageAction) -> AnyPublisher<MyPageMutation, Never> {
        switch action {
        case .didTapProfile:
            navigator.navigateToProfileEdit()
            return Empty().eraseToAnyPublisher()
        case .profileUpdated(let user):
            return [MyPageMutation.setUser(user), .presentSnackBar(BNSnackBarItem(text: "프로필을 수정했어요."))].publisher.eraseToAnyPublisher()
        case .profileEditLoadFailed:
            return Just(.presentSnackBar(BNSnackBarItem(text: "프로필을 불러오지 못했어요."))).eraseToAnyPublisher()
        case .didTapLeadingButton:
            return Just(.requestDismiss).eraseToAnyPublisher()
        case .viewWillAppear:
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    return .setUser(try await userRepository.getMe())
                } catch {
                    return .presentSnackBar(BNSnackBarItem(text: "프로필을 불러오지 못했어요."))
                }
            }
        case .didTapMenu(let menu):
            return authMutation { [weak self] in
                guard let self else { return .none }
                switch menu {
                case .accountInfo:
                    navigator.navigateToAccountSetting()
                case .blockingAccount:
                    navigator.navigateToBlockedAccounts()
                case .terms:
                    navigator.navigateToTerms()
                case .feedback:
                    return .setWebURL(URL(string: Constants.getValue(with: .userFeedbackURL)))
                }
                return .none
            }
        case .didDismissWebView:
            return Just(.setWebURL(nil)).eraseToAnyPublisher()
        }
    }

    public override func reduce(state: MyPageState, mutation: MyPageMutation) -> MyPageState {
        var state = state
        switch mutation {
        case .requestDismiss:
            state.dismissEventId += 1
        case .none:
            break
        case .setUser(let user):
            state.user = user
        case .setWebURL(let url):
            state.webURL = url
        case .presentSnackBar(let item):
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        }
        return state
    }
}

public extension MyPageReactor {
    struct Argument {
        let navigator: AuthNavigator

        public init(navigator: AuthNavigator) {
            self.navigator = navigator
        }
    }
}

