//
//  FeedDetailArgument.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Foundation
import Domain

@MainActor
public protocol FeedVoteDelegate: AnyObject {
    func didVote(result: VoteResult, optionID: Int)
}

public extension FeedDetailReactor {
    struct Argument {
        public let feedID: Int
        public let scrollToComments: Bool
        public let focusCommentInput: Bool
        public weak var delegate: FeedCommentDelegate?
        public weak var voteDelegate: FeedVoteDelegate?

        public init(
            feedID: Int, scrollToComments: Bool = false, focusCommentInput: Bool = false, delegate: FeedCommentDelegate? = nil,
            voteDelegate: FeedVoteDelegate? = nil
        ) {
            self.feedID = feedID
            self.scrollToComments = scrollToComments
            self.focusCommentInput = focusCommentInput
            self.delegate = delegate
            self.voteDelegate = voteDelegate
        }
    }
}
