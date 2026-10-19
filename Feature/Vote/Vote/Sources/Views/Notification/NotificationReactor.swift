//
//  NotificationReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor
import Domain
import Foundation
import SharedStore
import UserNotifications

public final class NotificationReactor: BaseReactor<NotificationAction, NotificationMutation, NotificationViewState> {
    private let notificationStore: any NotificationStoreType
    private let navigator: VoteNavigator
    private let onAppear: () -> Void
    private let mapper = NotificationItemMapper()
    private var subscriptions = Set<AnyCancellable>()
    private var notifications: [AppNotification]
    private var storeState: NotificationStoreState

    public init(notificationStore: any NotificationStoreType, argument: Argument) {
        self.notificationStore = notificationStore
        navigator = argument.navigator
        onAppear = argument.onAppear
        notifications = notificationStore.notifications
        storeState = notificationStore.state
        super.init(initialState: NotificationViewState())
        send(.storeChanged(notifications, storeState))
        Publishers.CombineLatest(notificationStore.notificationsPublisher, notificationStore.statePublisher)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.send(.storeChanged($0.0, $0.1)) }
            .store(in: &subscriptions)
    }

    public override func mutate(action: NotificationAction) -> AnyPublisher<NotificationMutation, Never> {
        switch action {
        case .didTapLeadingButton:
            return Just(.dismiss).eraseToAnyPublisher()
        case .viewWillAppear:
            onAppear()
            return VoteEffect.run { [weak self] () -> [NotificationMutation] in
                let settings = await UNUserNotificationCenter.current().notificationSettings()
                await self?.notificationStore.refresh(force: false)
                return [.setNotificationAuthorized([.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus))]
            }
        case .selectFilter(let filter):
            return VoteEffect.run { [weak self] () -> [NotificationMutation] in
                guard let self, notificationStore.state == .idle else { return [] }
                await notificationStore.refresh(force: true)
                return []
            }.prepend(.selectFilter(filter)).eraseToAnyPublisher()
        case .storeChanged(let notifications, let state):
            self.notifications = notifications
            storeState = state
            return Just(.storeChanged(notifications, state)).eraseToAnyPublisher()
        case .didTapNotification(let item):
            switch item.destination {
            case .home: navigator.navigateToHome()
            case .createVote: navigator.navigateToHome(); navigator.presentCreateVote()
            case .feedDetail(let id): navigator.navigateToFeedDetail(feedId: id)
            }
            guard !item.isRead else { return Empty().eraseToAnyPublisher() }
            return VoteEffect.run { [weak self] in
                await self?.notificationStore.markAsRead(id: item.id)
                return []
            }
        }
    }

    public override func reduce(state: NotificationViewState, mutation: NotificationMutation) -> NotificationViewState {
        var state = state
        switch mutation {
        case .dismiss: state.dismissEventID += 1
        case .selectFilter(let filter): state.selectedFilter = filter
        case .storeChanged: break
        case .setNotificationAuthorized(let authorized): state.isNotificationAuthorized = authorized
        }
        state.notifications = notifications.filter { mapper.includes($0, in: state.selectedFilter) }.map { mapper.make($0) }
        switch storeState {
        case .idle, .loading: state.phase = state.notifications.isEmpty ? .loading : .success
        case .failed: state.phase = state.notifications.isEmpty ? .error : .success
        case .loaded: state.phase = state.notifications.isEmpty ? .empty : .success
        }
        return state
    }
}

public extension NotificationReactor {
    struct Argument {
        let navigator: VoteNavigator
        let onAppear: () -> Void
        public init(navigator: VoteNavigator, onAppear: @escaping () -> Void = {}) {
            self.navigator = navigator
            self.onAppear = onAppear
        }
    }
}
