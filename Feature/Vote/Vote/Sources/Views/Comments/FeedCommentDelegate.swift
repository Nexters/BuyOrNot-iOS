//
//  FeedCommentDelegate.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

@MainActor
public protocol FeedCommentDelegate: AnyObject {
    func commentsDidChange(feedID: Int)
}
