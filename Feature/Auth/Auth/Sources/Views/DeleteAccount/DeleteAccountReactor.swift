//
//  DeleteAccountReactor.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain

public final class DeleteAccountReactor: BaseReactor<DeleteAccountAction, DeleteAccountMutation, DeleteAccountState> {
    private let userRepository: UserRepository
    private let tokenRepository: TokenRepository
    private let navigator: AuthNavigator

    public init(userRepository: UserRepository, tokenRepository: TokenRepository, argument: Argument) {
        self.userRepository = userRepository
        self.tokenRepository = tokenRepository
        self.navigator = argument.navigator
        var state = DeleteAccountState()
        state.name = userRepository.getCachedUser()?.nickname ?? ""
        super.init(initialState: state)
    }

    public override func mutate(action: DeleteAccountAction) -> AnyPublisher<DeleteAccountMutation, Never> {
        switch action {
        case .viewWillAppear:
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    return .setName(try await userRepository.getMe().nickname)
                } catch {
                    return .none
                }
            }
        case .didTapDeleteAccount:
            guard !currentState.isDeleting else { return Empty().eraseToAnyPublisher() }
            return Just(.requestDeleteConfirmation).eraseToAnyPublisher()
        case .didTapLeadingButton, .didTapKeepAccount:
            return Just(.requestDismiss).eraseToAnyPublisher()
        case .didConfirmDeleteAccount:
            guard !currentState.isDeleting else { return Empty().eraseToAnyPublisher() }
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    try await userRepository.deleteAccount()
                    tokenRepository.removeToken()
                    userRepository.clearCachedUser()
                    navigator.navigateToLogin()
                    return .setDeleting(false)
                } catch {
                    return .deletionFailed(BNSnackBarItem(text: "회원탈퇴에 실패했어요. 잠시 후 다시 시도해주세요."))
                }
            }
            .prepend(.setDeleting(true))
            .eraseToAnyPublisher()
        }
    }

    public override func reduce(state: DeleteAccountState, mutation: DeleteAccountMutation) -> DeleteAccountState {
        var state = state
        switch mutation {
        case .none:
            break
        case .setName(let name):
            state.name = name
        case .requestDeleteConfirmation:
            state.alert = confirmationAlert
            state.deleteAlertEventId += 1
        case .setDeleting(let isDeleting):
            state.alert = nil
            state.isDeleting = isDeleting
        case .requestDismiss:
            state.alert = nil
            state.dismissEventId += 1
        case .deletionFailed(let item):
            state.isDeleting = false
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        }
        return state
    }
}

private extension DeleteAccountReactor {
    var confirmationAlert: AlertConfig<DeleteAccountAction> {
        AlertConfig(
            title: "정말 탈퇴하시겠어요?",
            buttons: [
                AlertButtonConfig(text: "탈퇴하기", role: .secondary, action: .didConfirmDeleteAccount),
                AlertButtonConfig(text: "유지하기", role: .primary, action: .didTapKeepAccount)
            ]
        )
    }
}

public extension DeleteAccountReactor {
    struct Argument {
        let navigator: AuthNavigator

        public init(navigator: AuthNavigator) {
            self.navigator = navigator
        }
    }
}

