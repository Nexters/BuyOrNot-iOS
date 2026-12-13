//
//  NotificationType.swift
//  Domain
//
//  Created by 이조은 on 2/25/26.
//

public enum AppNotificationType: String {
    case myFeedVoted1 = "MY_FEED_VOTED_1"
    case myFeedVoted10 = "MY_FEED_VOTED_10"
    case myFeedClosed = "MY_FEED_CLOSED"
    case participatedFeedClosed = "PARTICIPATED_FEED_CLOSED"
    case marketingNoVote = "MARKETING_NO_VOTE"
    case marketingInactive3D = "MARKETING_INACTIVE_3D"
    case marketingInactive7D = "MARKETING_INACTIVE_7D"
    case marketingOnboardingInactive = "MARKETING_ONBOARDING_INACTIVE"
}
