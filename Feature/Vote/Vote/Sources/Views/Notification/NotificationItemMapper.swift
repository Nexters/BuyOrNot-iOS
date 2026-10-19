//
//  NotificationItemMapper.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Domain
import Foundation

struct NotificationItemMapper {
    func includes(_ notification: AppNotification, in filter: VoteNotificationFilter) -> Bool {
        switch filter {
        case .all:
            return true
        case .myVotes:
            return [
                AppNotificationType.myFeedVoted1,
                .myFeedVoted10,
                .myFeedClosed
            ].contains(notification.type)
        case .participated:
            return notification.type == .participatedFeedClosed
        }
    }

    func make(_ notification: AppNotification) -> NotificationItemData {
        NotificationItemData(
            id: String(notification.notificationId),
            imageURL: notification.viewUrl ?? "",
            status: statusText(for: notification.type),
            message: messageText(for: notification),
            timeAgo: timeAgoText(from: notification.voteClosedAt),
            isRead: notification.isRead,
            destination: destination(for: notification)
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
        case .marketingInactive3D, .marketingInactive7D, .marketingOnboardingInactive:
            "투표 작성"
        }
    }

    private func messageText(for notification: AppNotification) -> String {
        if notification.feedTitle.isEmpty == false {
            return notification.feedTitle
        }
        return notification.title
    }

    private func destination(for notification: AppNotification) -> NotificationItemDestination {
        switch notification.type {
        case .myFeedVoted1, .myFeedVoted10, .myFeedClosed, .participatedFeedClosed:
            guard let feedId = notification.feedId else {
                return .home
            }
            return .feedDetail(feedId)
        case .marketingNoVote:
            return .home
        case .marketingInactive3D, .marketingInactive7D, .marketingOnboardingInactive:
            return .createVote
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
