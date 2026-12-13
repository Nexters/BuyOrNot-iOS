//
//  HomeMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import DesignSystem
import Domain

public enum HomeMutation {
    case setVisibleTabs([HomeTab])
    case setChromeVisible(Bool)
    case selectTab(HomeTab)
    case selectFilter(HomeFilter)
    case selectCategories(Set<FeedCategory>)
    case setFeedPhase(VoteLoadingPhase)
    case setMyFeedPhase(VoteLoadingPhase)
    case setFeeds([VoteFeedData])
    case setMyFeeds([VoteFeedData])
    case appendFeeds([VoteFeedData])
    case setLoadingMore(Bool)
    case removeFeed(String)
    case beginVote(String, Int, String?)
    case voteFailed(VoteFeedData)
    case applyVote(VoteResult, Int)
    case synchronizeVote(VoteResult, Int)
    case setNotificationCount(Int)
    case updateComments(Int, Int, CommentPreview?)
    case hideBanner
    case snackBar(BNSnackBarItem)
}
