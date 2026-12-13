//
//  VoteNavigator.swift
//  Vote
//
//  Created by 문종식 on 2/21/26.
//

public protocol VoteNavigator {
    func navigateToHome()
    func navigateToNotification()
    func navigateToMyPage()
    func presentCreateVote()
    func navigateToFeedComments(feedId: Int, focusInput: Bool)
    func navigateToFeedDetail(feedId: Int)
}
