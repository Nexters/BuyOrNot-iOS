//
//  AppReactor.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

import Combine
import CombineReactor
import Domain
import Foundation
import SharedStore
import Splash
import Auth

final class AppReactor: BaseReactor<AppAction, AppMutation, AppState> {
    private let userRepository: UserRepository
    private let notificationStore: NotificationStoreType
    private let pushNotificationService: PushNotificationService
    private let pushPendingStore: AppPushPendingStore

    init(
        userRepository: UserRepository,
        notificationStore: NotificationStoreType,
        pushNotificationService: PushNotificationService = .shared,
        pushPendingStore: AppPushPendingStore = .shared
    ) {
        self.userRepository = userRepository
        self.notificationStore = notificationStore
        self.pushNotificationService = pushNotificationService
        self.pushPendingStore = pushPendingStore

        super.init(initialState: State())
    }

    override func mutate(action: AppAction) -> AnyPublisher<AppMutation, Never> {
        switch action {
        case .viewDidLoad:
            return asyncMutation { [pushNotificationService] in
                await pushNotificationService.requestAuthorizationIfNeeded()
                return .none
            }

        case .sceneDidBecomeActive:
            return asyncMutation { [pushNotificationService, userRepository] in
                await pushNotificationService.syncFCMTokenIfPossible(
                    userRepository: userRepository
                )
                return .none
            }

        case .reportAppOpenIfNeeded:
            guard currentState.hasReportedAppOpenOnLaunch == false,
                  currentState.isReportingAppOpen == false,
                  userRepository.getCachedUser() != nil else {
                return Just(.none).eraseToAnyPublisher()
            }

            return asyncMutation { [userRepository] in
                do {
                    try await userRepository.postAppOpen()
                    return .setAppOpenReportState(hasReported: true, isReporting: false)
                } catch {
#if DEBUG
                    print("[AppReactor] postAppOpen error: \(error)")
#endif
                    return .setAppOpenReportState(hasReported: false, isReporting: false)
                }
            }
            .prepend(.setIsReportingAppOpen(true))
            .eraseToAnyPublisher()

        case .splashCompleted(let result):
            switch result {
            case .member:
                return mutations([
                    .setDestination(.main),
                    .resolveInitialAppDestinationIfNeeded,
                ])
            case .unauthenticated:
                return mutations([
                    .clearPendingPushNavigation,
                    .setDestination(.login),
                    .resolveInitialAppDestinationIfNeeded,
                ])
            }

        case .loginCompleted:
            return mutations([
                .setDestination(.main),
                .resolveInitialAppDestinationIfNeeded,
            ])

        case .authSessionDidExpire:
            return asyncMutation { [notificationStore, pushPendingStore] in
                pushPendingStore.clear()
                await notificationStore.clear()
                return .setDestination(.login)
            }

        case .remotePushReceived:
            return asyncMutation { [notificationStore, userRepository] in
                guard userRepository.getCachedUser() != nil else {
                    return .none
                }
                await notificationStore.refresh(force: true)
                return .none
            }

        case .remotePushTapped(let userInfo):
            pushPendingStore.save(userInfo: userInfo)
            return Just(.none).eraseToAnyPublisher()

        case .openURL(let url):
            _ = pushPendingStore.save(url: url)
            return Just(.none).eraseToAnyPublisher()

        case .cancelCreateVoteExternalNavigation:
            return Just(.clearPendingPushNavigation).eraseToAnyPublisher()

        case .createVotePresentationChanged(let isPresented):
            guard isPresented == false else {
                return Just(.none).eraseToAnyPublisher()
            }
            return Just(.setAwaitingCreateVoteDismissForPush(false)).eraseToAnyPublisher()

        case .processPendingPushNavigation(let isCreateVotePresented):
            return processPendingPushNavigation(
                state: currentState,
                isCreateVotePresented: isCreateVotePresented
            )
        }
    }

    override func reduce(state: AppState, mutation: AppMutation) -> AppState {
        var newState = state

        switch mutation {
        case .none:
            break
        case .setDestination(let destination):
            newState.destination = destination
        case .setAwaitingCreateVoteDismissForPush(let isAwaiting):
            newState.isAwaitingCreateVoteDismissForPush = isAwaiting
        case .setIsReportingAppOpen(let isReporting):
            newState.isReportingAppOpen = isReporting
        case .setAppOpenReportState(let hasReported, let isReporting):
            newState.hasReportedAppOpenOnLaunch = hasReported
            newState.isReportingAppOpen = isReporting
        case .resolveInitialAppDestinationIfNeeded:
            guard newState.didResolveInitialAppDestination == false else {
                break
            }
            newState.didResolveInitialAppDestination = true
        case .route(let destination):
            newState.routeEvent = AppRouteEvent(
                id: newState.routeEvent.id + 1,
                destination: destination
            )
            newState.isAwaitingCreateVoteDismissForPush = false
        case .requestCreateVoteDismiss(let destination):
            newState.createVoteDismissRequestEvent = AppRouteEvent(
                id: newState.createVoteDismissRequestEvent.id + 1,
                destination: destination
            )
            newState.isAwaitingCreateVoteDismissForPush = true
        case .clearPendingPushNavigation:
            pushPendingStore.clear()
            newState.isAwaitingCreateVoteDismissForPush = false
        }

        return newState
    }
}

extension AppReactor: SplashDelegate {
    func didFinishSplash(_ result: AuthState) {
        Task { @MainActor [weak self] in
            self?.send(.splashCompleted(result))
        }
    }
}

extension AppReactor: LoginDelegate {
    func completeLogin(_ result: AuthState) {
        Task { @MainActor [weak self] in
            self?.send(.loginCompleted(result))
        }
    }
}

private extension AppReactor {
    func processPendingPushNavigation(
        state: AppState,
        isCreateVotePresented: Bool
    ) -> AnyPublisher<AppMutation, Never> {
        guard let destination = pushPendingStore.pendingDestination else {
            return Just(.none).eraseToAnyPublisher()
        }
        guard state.destination == .main else {
            return Just(.none).eraseToAnyPublisher()
        }

        if isCreateVotePresented {
            if case .createVote = destination {
                pushPendingStore.clear()
                return Just(.setAwaitingCreateVoteDismissForPush(false)).eraseToAnyPublisher()
            }

            guard state.isAwaitingCreateVoteDismissForPush == false else {
                return Just(.none).eraseToAnyPublisher()
            }
            return Just(.requestCreateVoteDismiss(destination)).eraseToAnyPublisher()
        }

        pushPendingStore.clear()
        return Just(.route(destination)).eraseToAnyPublisher()
    }

    func mutations(_ mutations: [AppMutation]) -> AnyPublisher<AppMutation, Never> {
        mutations.publisher.eraseToAnyPublisher()
    }

    func asyncMutation(
        _ operation: @escaping () async -> AppMutation
    ) -> AnyPublisher<AppMutation, Never> {
        Future { promise in
            Task {
                let mutation = await operation()
                promise(.success(mutation))
            }
        }
        .eraseToAnyPublisher()
    }
}
