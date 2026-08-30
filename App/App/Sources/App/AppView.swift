//
//  AppView.swift
//  App
//
//  Created by 이조은 on 2/14/26.
//

import SwiftUI
import Vote
import Auth
import Splash
import Domain
import Core

struct AppView: View {
    @EnvironmentObject var container: DIContainer
    @Environment(\.scenePhase) private var scenePhase
    @StateObject var viewModel: AppViewModel
    @State private var router = Router()
    @State private var isAwaitingCreateVoteDismissForPush = false
    @State private var didResolveInitialAppDestination = false
    @State private var hasReportedAppOpenOnLaunch = false
    @State private var isReportingAppOpen = false
    private let pushPendingStore = AppPushPendingStore.shared
    
    private var authNavigator: AuthNavigator {
        AppAuthNavigator(
            router: router,
            onNavigateToLogin: {
                router.popToRoot()
                withAnimation(.easeInOut(duration: 0.3)) {
                    viewModel.appDestination = .login
                }
            }
        )
    }
    
    private var voteNavigator: VoteNavigator {
        AppVoteNavigator(
            router: router,
            onNavigateToLogin: {
                router.popToRoot()
                withAnimation(.easeInOut(duration: 0.3)) {
                    viewModel.appDestination = .login
                }
            }
        )
    }
    
    init(viewModel: AppViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }
    
    var body: some View {
        Group {
            switch viewModel.appDestination {
            case .splash:
                SplashView(
                    viewModel: container.resolve(
                        argument: viewModel.splashViewModelArgument
                    )
                )
            case .login:
                LoginView(
                    viewModel: container.resolve(
                        argument: viewModel.loginViewModelArgument
                    )
                )
            case .main:
                NavigationStack(path: $router.path) {
                    HomeView(
                        viewModel: container.resolve(
                            argument: HomeViewModel.Argument(
                                navigator: voteNavigator
                            )
                        )
                    )
                    .appNavigationDestination(
                        container: container,
                        authNavigator: authNavigator,
                        voteNavigator: voteNavigator
                    )
                    .authNavigationDestination(
                        container: container,
                        authNavigator: authNavigator
                    )
                }
                .sheet(isPresented: $router.showCreateVote) {
                    NavigationStack {
                        CreateVoteView(
                            viewModel: container.resolve()
                        )
                    }
                    .presentationDetents([.large])
                    .presentationCornerRadius(18)
                }
                .environment(router)
            }
        }
        .task {
            await PushNotificationService.shared.requestAuthorizationIfNeeded()
            await MainActor.run {
                processPendingPushNavigationIfPossible()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                let userRepository: UserRepository = container.resolve()
                await PushNotificationService.shared.syncFCMTokenIfPossible(
                    userRepository: userRepository
                )
                await MainActor.run {
                    processPendingPushNavigationIfPossible()
                }
            }
        }
        .onChange(of: viewModel.appDestination) { _, destination in
            guard destination != .splash else { return }

            if destination != .main {
                Task { @MainActor in
                    clearPendingPushNavigation()
                    await clearNotificationState()
                }
            }

            if didResolveInitialAppDestination == false {
                didResolveInitialAppDestination = true

                if destination == .main {
                    Task {
                        let userRepository: UserRepository = container.resolve()
                        await reportAppOpenIfNeeded(userRepository: userRepository)
                    }
                }
            }

            Task { @MainActor in
                processPendingPushNavigationIfPossible()
            }
        }
        .onChange(of: router.showCreateVote) { _, isPresented in
            if isPresented == false {
                isAwaitingCreateVoteDismissForPush = false
                processPendingPushNavigationIfPossible()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .authSessionDidExpire)) { _ in
            Task { @MainActor in
                clearPendingPushNavigation()
                router.popToRoot()
                withAnimation(.easeInOut(duration: 0.3)) {
                    viewModel.appDestination = .login
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .didReceiveRemotePushPayload)) { _ in
            Task {
                await refreshNotificationsIfPossible()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .didTapRemotePushPayload)) { notification in
            guard let userInfo = notification.userInfo else {
                return
            }
            pushPendingStore.save(userInfo: userInfo)
            processPendingPushNavigationIfPossible()
        }
        .onOpenURL { url in
            guard pushPendingStore.save(url: url) else {
                return
            }
            processPendingPushNavigationIfPossible()
        }
        .onReceive(NotificationCenter.default.publisher(for: .cancelCreateVoteExternalNavigation)) { _ in
            clearPendingPushNavigation()
        }
    }

    @MainActor
    private func processPendingPushNavigationIfPossible() {
        guard let destination = pushPendingStore.pendingDestination else { return }
        guard viewModel.appDestination == .main else { return }

        if router.showCreateVote {
            if case .createVote = destination {
                pushPendingStore.clear()
                isAwaitingCreateVoteDismissForPush = false
                return
            }

            guard isAwaitingCreateVoteDismissForPush == false else { return }
            isAwaitingCreateVoteDismissForPush = true
            NotificationCenter.default.post(
                name: .requestCreateVoteDismissForExternalNavigation,
                object: nil,
                userInfo: destination.userInfo
            )
            return
        }

        route(to: destination)
    }

    @MainActor
    private func route(to destination: AppPushDestination) {
        pushPendingStore.clear()
        isAwaitingCreateVoteDismissForPush = false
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

    @MainActor
    private func clearPendingPushNavigation() {
        pushPendingStore.clear()
        isAwaitingCreateVoteDismissForPush = false
    }

    @MainActor
    private func clearNotificationState() async {
        let notificationStore: NotificationStoreType = container.resolve()
        await notificationStore.clear()
    }

    @MainActor
    private func refreshNotificationsIfPossible() async {
        let userRepository: UserRepository = container.resolve()
        guard userRepository.getCachedUser() != nil else { return }

        let notificationStore: NotificationStoreType = container.resolve()
        await notificationStore.refresh(force: true)
    }

    @MainActor
    private func reportAppOpenIfNeeded(userRepository: UserRepository) async {
        guard hasReportedAppOpenOnLaunch == false else { return }
        guard isReportingAppOpen == false else { return }
        guard userRepository.getCachedUser() != nil else { return }

        isReportingAppOpen = true

        do {
            try await userRepository.postAppOpen()
            hasReportedAppOpenOnLaunch = true
            isReportingAppOpen = false
        } catch {
            isReportingAppOpen = false
#if DEBUG
            print("[AppView] postAppOpen error: \(error)")
#endif
        }
    }
}
