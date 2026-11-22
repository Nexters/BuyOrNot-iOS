//
//  FeedAiDraft.swift
//  Domain
//
//  Created by 문종식 on 2026/11/21.
//

public struct FeedAiDraft {
    public let title: String?
    public let content: String?
    public let category: FeedCategory?
    public let price: Int64?

    public init(title: String?, content: String?, category: FeedCategory?, price: Int64?) {
        self.title = title
        self.content = content
        self.category = category
        self.price = price
    }
}
