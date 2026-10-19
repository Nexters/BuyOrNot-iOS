//
//  CreateVoteDelegate.swift
//  Vote
//
//  Created by 문종식 on 2026/10/10.
//

@MainActor
public protocol CreateVoteDelegate: AnyObject {
    func didCreateVote(feedID: Int)
}
