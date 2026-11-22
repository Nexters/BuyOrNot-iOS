//
//  FeedCommentState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import Domain
import Foundation

public struct FeedCommentContext: Equatable {
    public let isOwner: Bool
    public let isGuest: Bool
    public let hasVoted: Bool
    public let isClosed: Bool
    public let selectedVoteID: Int?
    public let profileImageURL: String?
    public let count: Int

    public init(isOwner: Bool, isGuest: Bool, hasVoted: Bool, isClosed: Bool, selectedVoteID: Int?, profileImageURL: String?, count: Int) {
        self.isOwner = isOwner
        self.isGuest = isGuest
        self.hasVoted = hasVoted
        self.isClosed = isClosed
        self.selectedVoteID = selectedVoteID
        self.profileImageURL = profileImageURL
        self.count = count
    }

    public var canView: Bool {
        isOwner || hasVoted || isClosed
    }
    public var canWrite: Bool {
        !isGuest && canView
    }
}

public struct FeedCommentState {
    public static let maximumInputLength = 300
    public var context: FeedCommentContext?
    public var comments: [Comment] = []
    public var rootComment: Comment?
    public var updatingLikeIDs: Set<Int> = []
    public var sort: CommentSort = .registered
    public var isLoading = false
    public var isLoadingNext = false
    public var hasNext = false
    public var nextCursor: Int?
    public var input = ""
    public var isSubmitting = false
    public var isSubmitBlocked = false
    public var count = 0
    public var alert: AlertConfig<FeedCommentAction>?
    public var notice: String?
    public var noticeID = 0

    public var canView: Bool {
        context?.canView == true
    }
    public var canWrite: Bool {
        context?.canWrite == true
    }
    public var canSubmit: Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return canWrite && !trimmed.isEmpty && trimmed.utf16.count <= Self.maximumInputLength && !isSubmitting && !isSubmitBlocked
    }
}

public extension FeedCommentState {
    func comment(id: Int) -> Comment? {
        comments.first { $0.id == id } ?? comments.lazy.flatMap(\.replies).first { $0.id == id }
    }
}
