//
//  HomeAction.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Domain

public enum HomeAction {
    case didTapComments(Int, focusInput: Bool)
    case refreshComments(Int)
    case synchronizeVote(VoteResult, Int)
    case viewDidLoad
    case retry
    case viewWillAppear
    case setChromeVisible(Bool)
    case selectTab(HomeTab)
    case selectFilter(HomeFilter)
    case selectCategories(Set<FeedCategory>)
    case loadMore(String)
    case didCreateVote
    case createNudgePresented
    case closeBanner
    case notificationCountChanged(Int)
    case didTapNotification
    case didTapProfile
    case didTapCreateVote
    case deleteFeed(String)
    case reportFeed(String)
    case blockUser(Int, String)
    case vote(String, Int)
    case didCopyShareLink
    case feedViewed(Int)
    case feedExited(Float, Int)
}
