//
//  CommentPage.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

public struct CommentPage {
    public let comments: [Comment]
    public let nextCursor: Int?
    public let hasNext: Bool

    public init(comments: [Comment], nextCursor: Int?, hasNext: Bool) {
        self.comments = comments
        self.nextCursor = nextCursor
        self.hasNext = hasNext
    }
}
