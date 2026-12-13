//
//  FeedCommentMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import Domain

public enum FeedCommentMutation {
    case beginLike(Int)
    case finishLike(Int, CommentLikeState?)
    case context(FeedCommentContext)
    case input(String)
    case sort(CommentSort)
    case beginLoad
    case beginNext
    case page(CommentPage, append: Bool)
    case loadFailed(next: Bool)
    case beginSubmit
    case posted
    case submitFailed(blocked: Bool)
    case remove(Int)
    case alert(AlertConfig<FeedCommentAction>?)
    case notice(String)
}
