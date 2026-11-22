//
//  FeedAiDraftResponse.swift
//  Service
//
//  Created by 문종식 on 2026/11/21.
//

import Domain
import Foundation

struct FeedAiDraftResponse: Decodable {
    let title: String?
    let content: String?
    let category: String?
    let price: Int64?

    func toDomain() -> FeedAiDraft {
        FeedAiDraft(
            title: title.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 },
            content: content.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 },
            category: category.map { FeedCategory(rawValue: $0) ?? .etc },
            price: price
        )
    }
}
