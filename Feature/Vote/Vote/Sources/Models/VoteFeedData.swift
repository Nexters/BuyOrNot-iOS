//
//  VoteFeedData.swift
//  Vote
//
//  Created by 이조은 on 1/31/26.
//

import Foundation
import Domain

/// Feed cell rendering data assembled from domain models for the Vote feature UI.
public struct VoteFeedData: Equatable {
    public let id: String
    public let userId: Int
    public let userName: String
    public let userProfileImageURL: String
    public let category: String
    public let timeAgo: String
    public let title: String?
    public let content: String
    public let productImageURLs: [String]
    public let firstImageSize: CGSize?
    public let price: String
    public let link: String?
    public let voteOptions: [VoteOption]
    public let selectedVoteId: Int?
    public let isPeriodDone: Bool
    public let isMine: Bool
    public let isVotingLocked: Bool
    public let canShowMenu: Bool
    public let hasVoted: Bool
    public let isSubmittingVote: Bool
    public let commentCount: Int
    public let latestComment: CommentPreview?
    public let voteClosedAt: Date?

    public init(
        id: String,
        userId: Int = 0,
        userName: String,
        userProfileImageURL: String,
        category: String,
        timeAgo: String,
        title: String? = nil,
        content: String,
        productImageURLs: [String],
        firstImageSize: CGSize? = nil,
        price: String,
        link: String? = nil,
        voteOptions: [VoteOption],
        selectedVoteId: Int? = nil,
        isPeriodDone: Bool = false,
        isMine: Bool = false,
        isVotingLocked: Bool = false,
        canShowMenu: Bool = true,
        hasVoted: Bool = false,
        isSubmittingVote: Bool = false,
        commentCount: Int = 0,
        latestComment: CommentPreview? = nil,
        voteClosedAt: Date? = nil
    ) {
        self.id = id
        self.userId = userId
        self.userName = userName
        self.userProfileImageURL = userProfileImageURL
        self.category = category
        self.timeAgo = timeAgo
        self.title = title
        self.content = content
        self.productImageURLs = productImageURLs
        self.firstImageSize = firstImageSize
        self.price = price
        self.link = link
        self.voteOptions = voteOptions
        self.selectedVoteId = selectedVoteId
        self.isPeriodDone = isPeriodDone
        self.isMine = isMine
        self.isVotingLocked = isVotingLocked
        self.canShowMenu = canShowMenu
        self.hasVoted = hasVoted
        self.isSubmittingVote = isSubmittingVote
        self.commentCount = commentCount
        self.latestComment = latestComment
        self.voteClosedAt = voteClosedAt
    }
}

public extension VoteFeedData {
    var isExpired: Bool { voteClosedAt.map { $0 <= Date() } ?? false }

    var canVote: Bool {
        !isExpired && !isVotingLocked && !isPeriodDone && !hasVoted && selectedVoteId == nil && !isSubmittingVote
    }

    func withComments(count: Int, preview: CommentPreview?) -> Self {
        copying(
            voteOptions: voteOptions, selectedVoteId: selectedVoteId, hasVoted: hasVoted,
            isSubmittingVote: isSubmittingVote, count: max(count, 0), preview: preview)
    }

    func beginningVote(optionID: Int, profileImageURL: String?) -> Self {
        let options = voteOptions.map {
            VoteOption(
                id: $0.id, text: $0.text, voteCount: $0.voteCount + ($0.id == optionID ? 1 : 0),
                imageURL: $0.id == optionID ? profileImageURL : nil)
        }
        return copying(
            voteOptions: options, selectedVoteId: optionID, hasVoted: hasVoted,
            isSubmittingVote: true, count: commentCount, preview: latestComment)
    }

    func restoringVote(from original: Self) -> Self {
        copying(
            voteOptions: original.voteOptions, selectedVoteId: original.selectedVoteId, hasVoted: original.hasVoted,
            isSubmittingVote: false, count: commentCount, preview: latestComment)
    }

    private func copying(
        voteOptions: [VoteOption], selectedVoteId: Int?, hasVoted: Bool, isSubmittingVote: Bool,
        count: Int, preview: CommentPreview?
    ) -> Self {
        Self(
            id: id, userId: userId, userName: userName, userProfileImageURL: userProfileImageURL,
            category: category, timeAgo: timeAgo, title: title, content: content,
            productImageURLs: productImageURLs, firstImageSize: firstImageSize, price: price, link: link,
            voteOptions: voteOptions, selectedVoteId: selectedVoteId, isPeriodDone: isPeriodDone,
            isMine: isMine, isVotingLocked: isVotingLocked, canShowMenu: canShowMenu,
            hasVoted: hasVoted, isSubmittingVote: isSubmittingVote, commentCount: count, latestComment: preview, voteClosedAt: voteClosedAt)
    }
}

extension VoteFeedData {
    func hasSameContent(as other: VoteFeedData) -> Bool {
        userName == other.userName && userProfileImageURL == other.userProfileImageURL && category == other.category &&
        timeAgo == other.timeAgo && title == other.title && content == other.content && productImageURLs == other.productImageURLs &&
        firstImageSize == other.firstImageSize && price == other.price && link == other.link && canShowMenu == other.canShowMenu
    }
}
