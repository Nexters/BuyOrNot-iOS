//
//  GuestCommentCreateInfo.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

public struct GuestCommentCreateInfo {
    public let content: String
    public let nickname: String
    public let password: String

    /// nickname은 서버의 게스트 닉네임 발급 API에서 받은 값.
    /// password는 이후 게스트 댓글 삭제 시 다시 필요합니다.
    public init(content: String, nickname: String, password: String) {
        self.content = content
        self.nickname = nickname
        self.password = password
    }
}
