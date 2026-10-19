//
//  CommentCreateRequest.swift
//  Service
//
//  Created by 문종식 on 2026/10/11.
//

struct CommentCreateRequest: Encodable {
    let content: String
}

struct GuestCommentCreateRequest: Encodable {
    let content: String
    let guestNickname: String
    let guestPassword: String
}
