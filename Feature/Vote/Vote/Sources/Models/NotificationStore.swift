//
//  NotificationStore.swift
//  Vote
//
//  Created by 문종식 on 8/30/26.
//

import Combine
import Domain
import Foundation

public enum NotificationStoreState: Equatable {
    case idle
    case loading
    case loaded
    case failed
}

public final class NotificationStore: ObservableObject {
    @Published public private(set) var notifications: [AppNotification]
    @Published public private(set) var state: NotificationStoreState

    public var unreadCount: Int {
        notifications.filter { $0.isRead == false }.count
    }

    public var unreadCountPublisher: AnyPublisher<Int, Never> {
        $notifications
            .map { $0.filter { $0.isRead == false }.count }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    public var notificationsPublisher: AnyPublisher<[AppNotification], Never> {
        $notifications.eraseToAnyPublisher()
    }

    public var statePublisher: AnyPublisher<NotificationStoreState, Never> {
        $state
            .removeDuplicates()
            .eraseToAnyPublisher()
    }

    private let notificationRepository: NotificationRepository
    private var hasLoaded = false

    public init(
        notificationRepository: NotificationRepository,
        notifications: [AppNotification] = [],
        state: NotificationStoreState = .idle
    ) {
        self.notificationRepository = notificationRepository
        self.notifications = notifications
        self.state = state
        self.hasLoaded = state == .loaded
    }

    @MainActor
    public func refresh(force: Bool = false) async {
        if force == false, hasLoaded {
            return
        }

        if notifications.isEmpty {
            state = .loading
        }

        do {
            notifications = try await notificationRepository.getNotifications(type: nil)
            state = .loaded
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch {
#if DEBUG
            print("[NotificationStore] refresh error: \(error)")
#endif
            state = .failed
        }
    }

    @MainActor
    public func markAsRead(id: String) async {
        guard let index = notifications.firstIndex(where: { String($0.notificationId) == id }),
              notifications[index].isRead == false else {
            return
        }

        let original = notifications[index]
        notifications[index] = original.with(isRead: true)

        do {
            try await notificationRepository.patchNotificationRead(id: id)
        } catch is CancellationError {
            restoreNotification(original, id: id)
        } catch {
            restoreNotification(original, id: id)
#if DEBUG
            print("[NotificationStore] markAsRead error: \(error)")
#endif
        }
    }

    @MainActor
    public func remove(id: String) {
        notifications.removeAll { String($0.notificationId) == id }
    }

    @MainActor
    public func clear() {
        notifications = []
        state = .idle
        hasLoaded = false
    }

    private func restoreNotification(_ notification: AppNotification, id: String) {
        guard let index = notifications.firstIndex(where: { String($0.notificationId) == id }) else {
            return
        }
        notifications[index] = notification
    }
}

private extension AppNotification {
    func with(isRead: Bool) -> AppNotification {
        AppNotification(
            notificationId: notificationId,
            feedId: feedId,
            feedTitle: feedTitle,
            type: type,
            title: title,
            body: body,
            isRead: isRead,
            voteClosedAt: voteClosedAt,
            resultPercent: resultPercent,
            resultLabel: resultLabel,
            viewUrl: viewUrl
        )
    }
}
