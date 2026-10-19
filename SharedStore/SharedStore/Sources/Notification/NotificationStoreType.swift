//
//  NotificationStoreType.swift
//  SharedStore
//
//  Created by 문종식 on 2026/09/25.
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

public protocol NotificationStoreType: AnyObject {
    var notifications: [AppNotification] { get }
    var state: NotificationStoreState { get }
    var unreadCount: Int { get }
    var unreadCountPublisher: AnyPublisher<Int, Never> { get }
    var notificationsPublisher: AnyPublisher<[AppNotification], Never> { get }
    var statePublisher: AnyPublisher<NotificationStoreState, Never> { get }

    func refresh(force: Bool) async
    func markAsRead(id: String) async
    func remove(id: String) async
    func clear() async
}
