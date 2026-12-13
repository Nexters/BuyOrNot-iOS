//
//  NotificationItemData.swift
//  Vote
//
//  Created by 문종식 on 2026/10/10.
//

public struct NotificationItemData: Identifiable {
    public let id: String
    public let imageURL: String
    public let status: String
    public let message: String
    public let timeAgo: String
    public var isRead: Bool
    let destination: NotificationItemDestination
}

enum NotificationItemDestination {
    case home
    case createVote
    case feedDetail(Int)
}
