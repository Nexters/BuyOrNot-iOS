//
//  SplashReactor.swift
//  Splash
//
//  Created by 문종식 on 2026/09/25.
//

import Combine
import CombineReactor
import Core
import Domain
import Foundation

public final class SplashReactor: BaseReactor<SplashAction, SplashMutation, SplashState> {
    private enum SplashConstants {
        static let minimumDisplayNanoseconds: UInt64 = 2_300_000_000
    }

    private let tokenRepository: TokenRepository
    private let userRepository: UserRepository
    private let appUpdateRepository: AppUpdateRepository
    private let delegate: SplashDelegate?

    public init(
        tokenRepository: TokenRepository,
        userRepository: UserRepository,
        appUpdateRepository: AppUpdateRepository,
        argument: Argument
    ) {
        self.tokenRepository = tokenRepository
        self.userRepository = userRepository
        self.appUpdateRepository = appUpdateRepository
        self.delegate = argument.delegate

        super.init(initialState: SplashState())
    }

    public override func mutate(action: SplashAction) -> AnyPublisher<SplashMutation, Never> {
        asyncMutation { [weak self] in
            guard let self else { return .none }

            switch action {
            case .viewDidLoad:
                return await startSplash()
                
            case .didTapForceUpdate:
                if let url = appStoreURL {
                    return .requestAppStore(url, shouldCompleteSplash: false)
                } else {
                    return .setAlert(nil)
                }
                
            case .didTapSoftUpdateLater:
                await completeSplash()
                return .setAlert(nil)
                
            case .didTapSoftUpdateNow:
                if let url = appStoreURL {
                    return .requestAppStore(url, shouldCompleteSplash: true)
                } else {
                    await completeSplash()
                    return .setAlert(nil)
                }

            case .didFinishOpeningAppStore:
                guard currentState.appStoreURL != nil else {
                    return .none
                }
                if currentState.shouldCompleteSplashAfterOpeningAppStore {
                    await completeSplash()
                }
                return .clearAppStoreURL
            }
        }
    }

    public override func reduce(state: SplashState, mutation: SplashMutation) -> SplashState {
        switch mutation {
        case .none:
            return state
        case .setAlert(let alert):
            return state.copyWith(alert: .some(alert))
        case .requestAppStore(let url, let shouldCompleteSplash):
            return state.copyWith(
                alert: .some(nil),
                appStoreURL: .some(url),
                shouldCompleteSplashAfterOpeningAppStore: shouldCompleteSplash
            )
        case .clearAppStoreURL:
            return state.copyWith(
                appStoreURL: .some(nil),
                shouldCompleteSplashAfterOpeningAppStore: false
            )
        }
    }
}

public extension SplashReactor {
    struct Argument {
        let delegate: SplashDelegate?

        public init(delegate: SplashDelegate?) {
            self.delegate = delegate
        }
    }
}

private extension SplashReactor {
    func startSplash() async -> SplashMutation {
        async let activation: Void = fetchAndActivate()

        _ = await (activation, sleepForMinimumDisplayTime())
        return await routeAfterVersionCheck()
    }

    func fetchAndActivate() async {
        try? await appUpdateRepository.fetchAndActivate()
    }

    func sleepForMinimumDisplayTime() async {
        try? await Task.sleep(nanoseconds: SplashConstants.minimumDisplayNanoseconds)
    }

    func routeAfterVersionCheck() async -> SplashMutation {
        let updateInfo = await appUpdateRepository.getAppUpdateInfo()
        let currentVersion = AppVersion(rawValue: Bundle.main.appVersionString)

        if currentVersion < updateInfo.minimumVersion {
            return .setAlert(forceUpdateAlert)
        }

        if updateInfo.updateStrategy == .force {
            return .setAlert(forceUpdateAlert)
        }

        if updateInfo.updateStrategy == .soft,
           currentVersion < updateInfo.latestVersion,
           appUpdateRepository.shouldShowSoftUpdateToday() {
            appUpdateRepository.markSoftUpdateShown()
            return .setAlert(softUpdateAlert)
        }

        await completeSplash()
        return .none
    }

    var forceUpdateAlert: AlertConfig<SplashAction> {
        AlertConfig(
            title: "필수 업데이트가 있어요",
            message: "서비스 이용을 위해 업데이트가 필요해요.",
            isEnableDismiss: false,
            buttons: [
                AlertButtonConfig(
                    text: "업데이트",
                    role: .primary,
                    action: .didTapForceUpdate,
                    dismissOnTap: false
                )
            ]
        )
    }

    var softUpdateAlert: AlertConfig<SplashAction> {
        AlertConfig(
            title: "새 버전이 출시됐어요",
            message: "더 나은 경험을 위해 업데이트를 권장해요.",
            isEnableDismiss: false,
            buttons: [
                AlertButtonConfig(text: "나중에", role: .secondary, action: .didTapSoftUpdateLater),
                AlertButtonConfig(text: "업데이트", role: .primary, action: .didTapSoftUpdateNow)
            ]
        )
    }

    var appStoreURL: URL? {
        let urlString = Constants.getValue(with: .appStoreURL)
        return URL(string: urlString)
    }

    func completeSplash() async {
        let authState = await validatedAuthState()
        delegate?.didFinishSplash(authState)
    }

    func validatedAuthState() async -> AuthState {
        let token = tokenRepository.getToken()
        guard token.isEmpty == false else {
            return .unauthenticated
        }

        do {
            _ = try await userRepository.getMe()
            return .member
        } catch {
            tokenRepository.removeToken()
            userRepository.clearCachedUser()
            return .unauthenticated
        }
    }

    func asyncMutation(_ handler: @escaping () async -> SplashMutation) -> AnyPublisher<SplashMutation, Never> {
        Future { promise in
            Task {
                let mutation = await handler()
                promise(.success(mutation))
            }
        }
        .eraseToAnyPublisher()
    }
}
