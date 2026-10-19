//
//  NotificationMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Domain
import SharedStore

public enum NotificationMutation {
    case dismiss
    case selectFilter(VoteNotificationFilter)
    case storeChanged([AppNotification], NotificationStoreState)
    case setNotificationAuthorized(Bool)
}
