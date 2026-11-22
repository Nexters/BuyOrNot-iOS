//
//  FeedRepository.swift
//  Domain
//
//  Created by 문종식 on 2/16/26.
//

public protocol FeedRepository {
    func createAiDraft(s3ObjectKeys: [String]) async throws -> FeedAiDraft
    func getHotVoteFeeds(cursor: String?, size: Int, category: String?) async throws -> HotVotePage
    func getVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage
    func getMyVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage
    func postVoteFeed(info: VoteCreateInfo) async throws -> Int
    func voteFeed(feedId: Int, choice: VoteChoice) async throws -> VoteResult
    func reportVoteFeed(feedId: Int) async throws
    func deleteVoteFeed(feedId: Int) async throws
    func getFeedDetail(feedId: Int) async throws -> Vote
}
