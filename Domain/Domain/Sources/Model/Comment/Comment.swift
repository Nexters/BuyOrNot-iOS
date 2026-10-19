//
//  Comment.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

import Foundation

public struct Comment {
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

    public init(
        id: Int,
        authorType: CommentAuthorType,
        nickname: String,
        profileImage: String?,
        content: String,
        isMine: Bool,
        isAuthor: Bool,
        voteChoice: VoteChoice?,
        createdAt: DateComponents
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
    }
}
