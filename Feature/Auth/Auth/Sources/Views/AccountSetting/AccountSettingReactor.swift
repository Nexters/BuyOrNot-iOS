//
//  AccountSettingReactor.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain

public final class AccountSettingReactor: BaseReactor<AccountSettingAction, AccountSettingMutation, AccountSettingState> {
    private let authRepository: AuthRepository
    private let userRepository: UserRepository
    private let tokenRepository: TokenRepository
    private let navigator: AuthNavigator

    public init(
        authRepository: AuthRepository,
        userRepository: UserRepository,
        tokenRepository: TokenRepository,
        argument: Argument
    ) {
        self.authRepository = authRepository
        self.userRepository = userRepository
        self.tokenRepository = tokenRepository
        self.navigator = argument.navigator
        var state = AccountSettingState()
        state.email = userRepository.getCachedUser()?.email ?? ""
        super.init(initialState: state)
    }

    public override func mutate(action: AccountSettingAction) -> AnyPublisher<AccountSettingMutation, Never> {
        switch action {
        case .didTapLeadingButton:
            return Just(.requestDismiss).eraseToAnyPublisher()
        case .viewWillAppear:
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    return .setEmail(try await userRepository.getMe().email)
                } catch {
                    return .presentSnackBar(BNSnackBarItem(text: "계정 정보를 불러오지 못했어요."))
                }
            }
        case .didTapMenu(let menu):
            guard !currentState.isLoggingOut else { return Empty().eraseToAnyPublisher() }
            switch menu {
            case .email:
                return Empty().eraseToAnyPublisher()
            case .logout:
                return Just(.requestLogoutConfirmation).eraseToAnyPublisher()
            case .deleteAccount:
                return authMutation { [weak self] in
                    self?.navigator.navigateToDeleteAccount()
                    return .none
                }
            }
        case .didConfirmLogout:
            guard !currentState.isLoggingOut else { return Empty().eraseToAnyPublisher() }
            return authMutation { [weak self] in
                guard let self else { return .none }
                let token = tokenRepository.getToken()
                if !token.refreshToken.isEmpty {
                    // 서버 로그아웃 실패 여부와 관계없이 로컬 세션을 정리합니다.
                    try? await authRepository.logout(refreshToken: token.refreshToken)
                }
                tokenRepository.removeToken()
                userRepository.clearCachedUser()
                navigator.navigateToLogin()
                return .setLoggingOut(false)
            }
            .prepend(.setLoggingOut(true))
            .eraseToAnyPublisher()
        }
    }

    public override func reduce(state: AccountSettingState, mutation: AccountSettingMutation) -> AccountSettingState {
        var state = state
        switch mutation {
        case .requestDismiss:
            state.alert = nil
            state.dismissEventId += 1
        case .none:
            break
        case .setEmail(let email):
            state.email = email
        case .requestLogoutConfirmation:
            state.alert = confirmationAlert
            state.logoutAlertEventId += 1
        case .setLoggingOut(let isLoggingOut):
            state.alert = nil
            state.isLoggingOut = isLoggingOut
        case .presentSnackBar(let item):
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        }
        return state
    }
}

private extension AccountSettingReactor {
    var confirmationAlert: AlertConfig<AccountSettingAction> {
        AlertConfig(
            title: "로그아웃 하시겠어요?",
            buttons: [
                AlertButtonConfig(text: "로그아웃", role: .secondary, action: .didConfirmLogout),
                AlertButtonConfig(text: "유지하기", role: .primary)
            ]
        )
    }
}

public extension AccountSettingReactor {
    struct Argument {
        let navigator: AuthNavigator

        public init(navigator: AuthNavigator) {
            self.navigator = navigator
        }
    }
}

