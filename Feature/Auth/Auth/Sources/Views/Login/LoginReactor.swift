//
//  LoginReactor.swift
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
import GoogleSignIn
import KakaoSDKAuth

public final class LoginReactor: BaseReactor<LoginAction, LoginMutation, LoginState> {
    private let authRepository: AuthRepository
    private let tokenRepository: TokenRepository
    private let userRepository: UserRepository
    private let delegate: LoginDelegate?

    public init(
        authRepository: AuthRepository,
        tokenRepository: TokenRepository,
        userRepository: UserRepository,
        argument: Argument
    ) {
        self.authRepository = authRepository
        self.tokenRepository = tokenRepository
        self.userRepository = userRepository
        self.delegate = argument.delegate

        super.init(initialState: LoginState())
    }

    public override func mutate(action: LoginAction) -> AnyPublisher<LoginMutation, Never> {
        switch action {
        case .didTapLogin(let type):
            guard !currentState.isLoading else {
                return Empty().eraseToAnyPublisher()
            }
            return asyncMutation { [weak self] in
                await self?.login(with: type) ?? .none
            }
            .prepend(.setLoading(true))
            .append(.setLoading(false))
            .eraseToAnyPublisher()

        case .didOpenURL(let url):
            return asyncMutation { [weak self] in
                self?.handleAuthURL(url)
                return .none
            }

        case .didTapPolicyURL(let url):
            return Just(.setWebURL(url)).eraseToAnyPublisher()

        case .didDismissWebView:
            return Just(.setWebURL(nil)).eraseToAnyPublisher()
        }
    }

    public override func reduce(
        state: LoginState,
        mutation: LoginMutation
    ) -> LoginState {
        var newState = state

        switch mutation {
        case .none:
            break
        case .setLoading(let isLoading):
            newState.isLoading = isLoading
        case .setWebURL(let url):
            newState.webURL = url
        case .presentErrorSnackBar(let item):
            newState.snackBarEvent = LoginSnackBarEvent(
                id: state.snackBarEvent.id + 1,
                item: item
            )
        }

        return newState
    }
}

public extension LoginReactor {
    struct Argument {
        let delegate: LoginDelegate?

        public init(delegate: LoginDelegate?) {
            self.delegate = delegate
        }
    }
}

private extension LoginReactor {
    @MainActor
    func login(with type: LoginType) async -> LoginMutation {
        switch type {
        case .google:
            return await loginWithGoogle()
        case .apple:
            return await loginWithApple()
        case .kakao:
            return await loginWithKakao()
        }
    }

    @MainActor
    func loginWithGoogle() async -> LoginMutation {
        await withCheckedContinuation { continuation in
            GoogleAuth().requestLogin { [weak self] gidSignInResult in
                Task { @MainActor [weak self] in
                    guard let self,
                          let idToken = gidSignInResult?.user.idToken?.tokenString else {
                        continuation.resume(returning: Self.errorSnackBarMutation)
                        return
                    }

                    do {
                        let session = try await authRepository.loginWithGoogle(idToken: idToken)
                        completeLogin(with: session)
                        continuation.resume(returning: .none)
                    } catch {
#if DEBUG
                        print("🚨 Login failed: \(error)")
#endif
                        continuation.resume(returning: Self.errorSnackBarMutation)
                    }
                }
            }
        }
    }

    @MainActor
    func loginWithApple() async -> LoginMutation {
        let appleAuth = AppleAuth()
        return await withCheckedContinuation { continuation in
            appleAuth.requestLogin { [weak self] authorizationCode in
                Task { @MainActor [weak self] in
                    defer {
                        appleAuth.clearDelegate()
                    }

                    guard let self,
                          let authorizationCode else {
                        continuation.resume(returning: Self.errorSnackBarMutation)
                        return
                    }

                    do {
                        let session = try await authRepository.loginWithApple(
                            authorizationCode: authorizationCode
                        )
                        completeLogin(with: session)
                        continuation.resume(returning: .none)
                    } catch {
#if DEBUG
                        print("🚨 Login failed: \(error)")
#endif
                        continuation.resume(returning: Self.errorSnackBarMutation)
                    }
                }
            }
        }
    }

    @MainActor
    func loginWithKakao() async -> LoginMutation {
        await withCheckedContinuation { continuation in
            KakaoAuth().requestLogin { [weak self] oauthToken in
                Task { @MainActor [weak self] in
                    guard let self,
                          let oauthToken else {
                        continuation.resume(returning: Self.errorSnackBarMutation)
                        return
                    }

                    do {
                        let session = try await authRepository.loginWithKakao(
                            accessToken: oauthToken.accessToken
                        )
                        completeLogin(with: session)
                        continuation.resume(returning: .none)
                    } catch {
#if DEBUG
                        print("🚨 Login failed: \(error)")
#endif
                        continuation.resume(returning: Self.errorSnackBarMutation)
                    }
                }
            }
        }
    }

    @MainActor
    func completeLogin(with session: AuthSession) {
        tokenRepository.saveToken(session.token)
        userRepository.cacheUser(session.user)
        delegate?.completeLogin(.member)
    }

    @MainActor
    func handleAuthURL(_ url: URL) {
        if GIDSignIn.sharedInstance.handle(url) {
            return
        }

        if AuthApi.isKakaoTalkLoginUrl(url) {
            _ = AuthController.handleOpenUrl(url: url)
        }
    }

    static var errorSnackBarMutation: LoginMutation {
        .presentErrorSnackBar(
            BNSnackBarItem(
                text: "오류가 발생했습니다. 잠시 후 다시 시도해주세요.",
                icon: .close,
                color: ColorPalette.red100
            )
        )
    }

    func asyncMutation(
        _ operation: @escaping @MainActor () async -> LoginMutation
    ) -> AnyPublisher<LoginMutation, Never> {
        Deferred {
            Future<LoginMutation, Never> { promise in
                Task { @MainActor in
                    let mutation = await operation()
                    promise(.success(mutation))
                }
            }
        }
        .eraseToAnyPublisher()
    }
}
