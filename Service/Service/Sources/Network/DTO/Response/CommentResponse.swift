//
//  CommentResponse.swift
//  Service
//
//  Created by 문종식 on 2026/10/11.
//

struct CommentPageResponse: Decodable {
    let content: [CommentResponse]
    let nextCursor: Int?
    let hasNext: Bool
}

struct CommentResponse: Decodable {
    enum AuthorType: String, Decodable {
        case member = "MEMBER"
        case guest = "GUEST"
    }

    enum Choice: String, Decodable {
        case yes = "YES"
        case no = "NO"
    }

    let id: Int
    let authorType: AuthorType
    let nickname: String
    let profileImage: String?
    let content: String
    let isMine: Bool
    let isAuthor: Bool
    let voteChoice: Choice?
    let createdAt: String
    let replies: [CommentResponse]?
    let replyCount: Int?
    let likeCount: Int?
    let isLiked: Bool?
}

struct CommentLikeResponse: Decodable {
    let likeCount: Int
    let isLiked: Bool
}
