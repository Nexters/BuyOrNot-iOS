//
//  Comment.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

import Foundation

public struct Comment: Equatable {
    public let id: Int
    public let authorType: CommentAuthorType
    public let nickname: String
    public let profileImage: String?
    public let content: String
    /// 조회 중인 회원 본인이 작성한 댓글인지 여부.
    public let isMine: Bool
    /// 댓글 작성자가 피드 원작성자인지 여부.
    public let isAuthor: Bool
    public let voteChoice: VoteChoice?
    public let createdAt: DateComponents
    public let replies: [Comment]
    public let replyCount: Int
    public let likeCount: Int
    public let isLiked: Bool

    public init(
        id: Int,
        authorType: CommentAuthorType,
        nickname: String,
        profileImage: String?,
        content: String,
        isMine: Bool,
        isAuthor: Bool,
        voteChoice: VoteChoice?,
        createdAt: DateComponents,
        replies: [Comment] = [],
        replyCount: Int? = nil,
        likeCount: Int = 0,
        isLiked: Bool = false
    ) {
        self.id = id
        self.authorType = authorType
        self.nickname = nickname
        self.profileImage = profileImage
        self.content = content
        self.isMine = isMine
        self.isAuthor = isAuthor
        self.voteChoice = voteChoice
        self.createdAt = createdAt
        self.replies = replies
        self.replyCount = replyCount ?? replies.count
        self.likeCount = likeCount
        self.isLiked = isLiked
    }
}

public struct CommentLikeState {
    public let likeCount: Int
    public let isLiked: Bool
    public init(likeCount: Int, isLiked: Bool) {
        self.likeCount = likeCount
        self.isLiked = isLiked
    }
}

public extension Comment {
    func updatingLike(_ state: CommentLikeState) -> Comment {
        Comment(id: id, authorType: authorType, nickname: nickname, profileImage: profileImage,
                content: content, isMine: isMine, isAuthor: isAuthor, voteChoice: voteChoice,
                createdAt: createdAt, replies: replies, replyCount: replyCount,
                likeCount: state.likeCount, isLiked: state.isLiked)
    }
}

public extension Comment {
    func removingReply(id: Int) -> Comment {
        let remaining = replies.filter { $0.id != id }
        return Comment(id: self.id, authorType: authorType, nickname: nickname, profileImage: profileImage,
                       content: content, isMine: isMine, isAuthor: isAuthor, voteChoice: voteChoice,
                       createdAt: createdAt, replies: remaining, replyCount: max(0, replyCount - (replies.count - remaining.count)),
                       likeCount: likeCount, isLiked: isLiked)
    }
}
