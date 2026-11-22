//
//  FeedRepositoryImpl.swift
//  Service
//
//  Created by 문종식 on 2/16/26.
//


import Domain
import Foundation

public class FeedRepositoryImpl: FeedRepository {
    private let apiClient: NetworkClientProtocol
    
    public init() {
        self.apiClient = NetworkClient.shared
    }
    
    private func request<T: Decodable>(_ endpoint: FeedEndpoint) async throws -> T {
        try await apiClient.request(endpoint)
    }
    
    private func request(_ endpoint: FeedEndpoint) async throws {
        try await apiClient.request(endpoint)
    }
    
    public func getHotVoteFeeds(cursor: String?, size: Int, category: String?) async throws -> HotVotePage {
        let response: BaseResponse<HotFeedPageResponse> = try await request(.getHotFeeds(cursor: cursor, size: size, category: category))
        return HotVotePage(votes: response.data.content.map { $0.toDomain() }, nextCursor: response.data.nextCursor, hasNext: response.data.hasNext)
    }

    public func getVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage {
        let response: BaseResponse<FeedPageResponse> = try await request(
            .getFeeds(cursor: cursor, size: size, feedStatus: feedStatus, category: category)
        )
        let page = response.data
        return VotePage(
            votes: page.content.map { $0.toDomain() },
            nextCursor: page.nextCursor,
            hasNext: page.hasNext
        )
    }

    public func getMyVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage {
        let response: BaseResponse<FeedPageResponse> = try await request(
            .getMyFeeds(cursor: cursor, size: size, feedStatus: feedStatus, category: category)
        )
        let page = response.data
        return VotePage(
            votes: page.content.map { $0.toDomain() },
            nextCursor: page.nextCursor,
            hasNext: page.hasNext
        )
    }

    public func postVoteFeed(info: VoteCreateInfo) async throws -> Int {
        let body = PostFeedRequest(
            category: info.category.rawValue,
            price: info.price,
            link: info.link,
            title: info.title,
            content: info.content,
            images: info.images.map {
                PostFeedImageRequest(
                    s3ObjectKey: $0.s3ObjectKey,
                    imageWidth: $0.imageWidth,
                    imageHeight: $0.imageHeight
                )
            }
        )
        let response: BaseResponse<PostFeedResponse> = try await request(.postFeeds(body))
        return response.data.feedId
    }

    public func createAiDraft(s3ObjectKeys: [String]) async throws -> FeedAiDraft {
        let response: BaseResponse<FeedAiDraftResponse> = try await request(.createAiDraft(.init(s3ObjectKeys: s3ObjectKeys)))
        return response.data.toDomain()
    }

    public func voteFeed(feedId: Int, choice: VoteChoice) async throws -> VoteResult {
        let body = PostVoteRequest(choice: choice.apiValue)
        let response: BaseResponse<VoteResultResponse> = try await request(
            .postVote(feedId: feedId, body: body)
        )
        guard let result = response.data.toDomain() else {
            throw NetworkError.decodingFailed(
                NSError(domain: "VoteResultResponse", code: -1)
            )
        }
        return result
    }

    public func reportVoteFeed(feedId: Int) async throws {
        try await request(.postFeedsReport(feedId))
    }
    
    public func deleteVoteFeed(feedId: Int) async throws {
        try await request(.deleteFeeds(feedId))
    }

    public func getFeedDetail(feedId: Int) async throws -> Vote {
        let response: BaseResponse<FeedsResponse> = try await request(.getFeed(feedId: feedId))
        return response.data.toDomain()
    }
}
