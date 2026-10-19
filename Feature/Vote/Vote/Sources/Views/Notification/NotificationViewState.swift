//
//  NotificationViewState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

public enum VoteNotificationFilter: String, CaseIterable {
    case all = "전체"
    case myVotes = "내가 올린 투표"
    case participated = "참여한 투표"
}

public struct NotificationViewState {
    public var dismissEventID = 0
    public var phase: VoteLoadingPhase = .loading
    public var notifications: [NotificationItemData] = []
    public var selectedFilter: VoteNotificationFilter = .all
    public var isNotificationAuthorized = false
}
