//
//  VoteWritingAnalytics.swift
//  Vote
//
//  Created by 문종식 on 2026/11/21.
//

enum VoteWritingMode: String { case ai, aiFailed = "ai_failed", manual }
enum VoteAiDraftResult: String { case success, empty, failed, cancelled }
enum VoteWritingField: String, CaseIterable {
    case images, category, price, link, title, content
    static let aiFields: [Self] = [.title, .content, .category, .price]
}
