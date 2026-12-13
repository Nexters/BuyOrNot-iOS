//
//  AppNavigator.swift
//  App
//
//  Created by 문종식 on 2/21/26.
//

import Vote

final class AppVoteNavigator: VoteNavigator {
    private let router: Router

    init(router: Router) {
        self.router = router
    }

    func navigateToHome() {
        router.popToRoot()
    }

    func navigateToNotification() {
        router.navigate(to: VoteDestination.notification)
    }

    func navigateToMyPage() {
        router.navigate(to: VoteDestination.myPage)
    }

    func presentCreateVote() {
        router.showCreateVote = true
    }

    func navigateToFeedComments(feedId: Int, focusInput: Bool) {
        router.navigate(to: VoteDestination.feedComments(feedId: feedId, focusInput: focusInput))
    }

    func navigateToFeedDetail(feedId: Int) {
        router.navigate(to: VoteDestination.feedDetail(feedId: feedId))
    }
}
