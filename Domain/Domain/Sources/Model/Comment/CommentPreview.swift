//
//  CommentPreview.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

public struct CommentPreview: Equatable {
    public let authorType: CommentAuthorType
    public let nickname: String
    public let profileImage: String?
    public let content: String
    public let isAuthor: Bool
    public let voteChoice: VoteChoice?

    public init(authorType: CommentAuthorType, nickname: String, profileImage: String?, content: String, isAuthor: Bool, voteChoice: VoteChoice?) {
        self.authorType = authorType
        self.nickname = nickname
        self.profileImage = profileImage
        self.content = content
        self.isAuthor = isAuthor
        self.voteChoice = voteChoice
    }
}
