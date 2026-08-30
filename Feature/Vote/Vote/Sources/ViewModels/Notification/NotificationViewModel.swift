//
//  NotificationViewModel.swift
//  Vote
//
//  Created by 이조은 on 2/25/26.
//

import Domain
import SwiftUI
import Combine

public struct NotificationItemData: Identifiable {
    public let id: String
    public let imageURL: String
    public let status: String
    public let message: String
    public let timeAgo: String
    public var isRead: Bool
    public let feedId: Int
}

public final class NotificationViewModel: ObservableObject {
    private let notificationStore: NotificationStore
    private let navigator: VoteNavigator
    private let onAppearHandler: () -> Void
    private var anyCancellable = Set<AnyCancellable>()

    @Published var state: NotificationState = .loading
    @Published var notifications: [NotificationItemData] = []
    @Published var selectedFilter: NotificationFilter = .all

    public init(notificationStore: NotificationStore, argument: NotificationViewModel.Argument) {
        self.notificationStore = notificationStore
        self.navigator = argument.navigator
        self.onAppearHandler = argument.onAppear
        bindNotificationStore()
        applyStoreSnapshot()
    }

    func didTapNotification(_ item: NotificationItemData) {
        if item.isRead == false {
            Task {
                await notificationStore.markAsRead(id: item.id)
            }
        }

        navigator.navigateToFeedDetail(feedId: item.feedId)
    }

    func onAppear() {
        onAppearHandler()
    }

    @MainActor
    func fetchNotifications(force: Bool = false) async {
        await notificationStore.refresh(force: force)
        applyStoreSnapshot()
    }

    @MainActor
    func applyFilter(_ filter: NotificationFilter) async {
        selectedFilter = filter
        applyStoreSnapshot()
        if notificationStore.state == .idle {
            await notificationStore.refresh()
        }
    }

    private func bindNotificationStore() {
        Publishers.CombineLatest(
            notificationStore.notificationsPublisher,
            notificationStore.statePublisher
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _, _ in
            self?.applyStoreSnapshot()
        }
        .store(in: &anyCancellable)
    }

    private func applyStoreSnapshot() {
        let filteredNotifications = notificationStore.notifications
            .filter { includes($0, in: selectedFilter) }

        notifications = filteredNotifications.map { toItemData($0) }

        switch notificationStore.state {
        case .idle, .loading:
            state = notifications.isEmpty ? .loading : .success
        case .failed:
            state = notifications.isEmpty ? .error : .success
        case .loaded:
            state = notifications.isEmpty ? .empty : .success
        }
    }

    private func includes(_ notification: AppNotification, in filter: NotificationFilter) -> Bool {
        switch filter {
        case .all:
            return true
        case .myVotes:
            return notification.type == .myFeedClosed
        case .participated:
            return notification.type == .participatedFeedClosed
        }
    }

    private func toItemData(_ notification: AppNotification) -> NotificationItemData {
        NotificationItemData(
            id: String(notification.notificationId),
            imageURL: notification.viewUrl ?? "",
            status: statusText(for: notification.type),
            message: notification.feedTitle,
            timeAgo: timeAgoText(from: notification.voteClosedAt),
            isRead: notification.isRead,
            feedId: notification.feedId
        )
    }

    private func statusText(for type: AppNotificationType) -> String {
        switch type {
        case .myFeedVoted1:
            "첫 투표 참여"
        case .myFeedVoted10:
            "10명 참여"
        case .myFeedClosed, .participatedFeedClosed:
            "투표 종료"
        case .marketingNoVote:
            "투표 등록"
        }
    }

    private func timeAgoText(from components: DateComponents) -> String {
        let calendar = Calendar.current
        guard let date = calendar.date(from: components) else {
            return ""
        }
        let now = Date()
        let diff = calendar.dateComponents([.minute, .hour, .day], from: date, to: now)

        if let day = diff.day, day >= 7 {
            let weeks = day / 7
            return "\(weeks)주 전"
        } else if let day = diff.day, day >= 1 {
            return "\(day)일 전"
        } else if let hour = diff.hour, hour >= 1 {
            return "\(hour)시간 전"
        } else if let minute = diff.minute, minute >= 1 {
            return "\(minute)분 전"
        } else {
            return "방금 전"
        }
    }
}

public extension NotificationViewModel {
    struct Argument {
        let navigator: VoteNavigator
        let onAppear: () -> Void

        public init(navigator: VoteNavigator, onAppear: @escaping () -> Void = {}) {
            self.navigator = navigator
            self.onAppear = onAppear
        }
    }
}
