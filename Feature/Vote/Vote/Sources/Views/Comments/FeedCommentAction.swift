//
//  FeedCommentAction.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Domain

public enum FeedCommentAction: Equatable {
    case configure(FeedCommentContext, forceReload: Bool = false)
    case changeInput(String)
    case toggleLike(Int)
    case submit
    case selectSort(CommentSort)
    case loadNext
    case reload
    case requestDelete(Int)
    case requestReport(Int)
    case confirmDelete(Int)
    case confirmReport(Int)
    case dismissAlert
}
