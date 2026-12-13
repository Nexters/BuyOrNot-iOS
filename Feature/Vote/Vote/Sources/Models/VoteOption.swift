//
//  VoteOption.swift
//  Vote
//
//  Created by 문종식 on 2026/10/10.
//

public struct VoteOption: Identifiable, Equatable {
    public let id: Int
    public let text: String
    public let voteCount: Int
    public let imageURL: String?

    public init(id: Int, text: String, voteCount: Int, imageURL: String? = nil) {
        self.id = id
        self.text = text
        self.voteCount = voteCount
        self.imageURL = imageURL
    }
}
