//
//  NotificationAction.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Domain
import SharedStore

public enum NotificationAction {
    case didTapLeadingButton
    case viewWillAppear
    case selectFilter(VoteNotificationFilter)
    case didTapNotification(NotificationItemData)
    case storeChanged([AppNotification], NotificationStoreState)
}
