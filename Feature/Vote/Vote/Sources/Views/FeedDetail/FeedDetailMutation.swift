//
//  FeedDetailMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import DesignSystem
import Domain

public enum FeedDetailMutation {
    case setPhase(VoteLoadingPhase)
    case setFeed(VoteFeedData?)
    case beginVote(Int, String?)
    case voteFailed(VoteFeedData)
    case applyVote(VoteResult, Int)
    case snackBar(BNSnackBarItem)
    case dismiss
}
