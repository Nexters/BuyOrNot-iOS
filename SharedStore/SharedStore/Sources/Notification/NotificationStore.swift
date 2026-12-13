//
//  NotificationStore.swift
//  SharedStore
//
//  Created by 문종식 on 2026/09/25.
//

import Combine
import Domain
import Foundation

/// 앱 전역에서 알림 목록과 읽지 않은 개수를 단일 상태로 관리합니다.
public final class NotificationStore: ObservableObject, NotificationStoreType {
    @Published public private(set) var notifications: [AppNotification]
    @Published public private(set) var state: NotificationStoreState

    public var unreadCount: Int {
        notifications.filter {
            $0.isRead == false
        }.count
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
    private var refreshTask: Task<Void, Never>?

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

    public func refresh(force: Bool = false) async {
        if force == false, hasLoaded {
            return
        }

        if let refreshTask {
            await refreshTask.value
            return
        }

        await MainActor.run {
            if self.notifications.isEmpty {
                self.state = .loading
            }
        }

        let task = Task { [weak self, notificationRepository] in
            do {
                let items = try await notificationRepository.getNotifications(type: nil)
                await MainActor.run {
                    guard let self else { return }
                    self.notifications = items
                    self.state = .loaded
                    self.hasLoaded = true
                    self.refreshTask = nil
                }
            } catch is CancellationError {
                await MainActor.run {
                    self?.refreshTask = nil
                }
            } catch {
                await MainActor.run {
                    guard let self else { return }
                    self.state = .failed
                    self.refreshTask = nil
                }
#if DEBUG
                print("[NotificationStore] refresh error: \(error)")
#endif
            }
        }

        refreshTask = task
        await task.value
    }

    public func markAsRead(id: String) async {
        let original = await MainActor.run { () -> AppNotification? in
            guard let index = self.notifications.firstIndex(where: { String($0.notificationId) == id }),
                  self.notifications[index].isRead == false else {
                return nil
            }

            let original = self.notifications[index]
            self.notifications[index] = original.with(isRead: true)
            return original
        }

        guard let original else { return }

        do {
            try await notificationRepository.patchNotificationRead(id: id)
        } catch is CancellationError {
            await MainActor.run {
                self.restoreNotification(original, id: id)
            }
        } catch {
            await MainActor.run {
                self.restoreNotification(original, id: id)
            }
#if DEBUG
            print("[NotificationStore] markAsRead error: \(error)")
#endif
        }
    }

    public func remove(id: String) async {
        await MainActor.run {
            self.notifications.removeAll { String($0.notificationId) == id }
        }
    }

    public func clear() async {
        await MainActor.run {
            self.notifications = []
            self.state = .idle
            self.hasLoaded = false
            self.refreshTask?.cancel()
            self.refreshTask = nil
        }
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
