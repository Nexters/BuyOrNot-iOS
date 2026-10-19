//
//  CommentRepositoryImpl.swift
//  Service
//
//  Created by 문종식 on 2026/10/11.
//

import Domain

public final class CommentRepositoryImpl: CommentRepository {
    private let apiClient: NetworkClientProtocol

    public init() {
        apiClient = NetworkClient.shared
    }

    init(apiClient: NetworkClientProtocol) {
        self.apiClient = apiClient
    }

    private func request<Response: Decodable>(_ endpoint: Endpoint) async throws -> Response {
        do {
            return try await apiClient.request(endpoint)
        } catch NetworkError.commentFailure(let failure) {
            throw failure
        }
    }

    private func request(_ endpoint: Endpoint) async throws {
        do {
            try await apiClient.request(endpoint)
        } catch NetworkError.commentFailure(let failure) {
            throw failure
        }
    }

    public func getComments(
        feedId: Int,
        cursor: Int? = nil,
        size: Int? = nil,
        sort: CommentSort = .registered
    ) async throws -> CommentPage {
        let response: BaseResponse<CommentPageResponse> = try await request(
            CommentEndpoint.getComments(feedId: feedId, cursor: cursor, size: size, sort: sort)
        )
        do {
            return try response.data.toDomain()
        } catch {
            throw NetworkError.decodingFailed(error)
        }
    }

    public func postComment(feedId: Int, content: String) async throws -> Int {
        let response: BaseResponse<CommentCreateResponse> = try await request(
            CommentEndpoint.postComment(feedId: feedId, body: CommentCreateRequest(content: content))
        )
        return response.data.id
    }

    public func postGuestComment(
        feedId: Int,
        info: GuestCommentCreateInfo,
        deviceId: String? = nil
    ) async throws -> Int {
        let body = GuestCommentCreateRequest(
            content: info.content,
            guestNickname: info.nickname,
            guestPassword: info.password
        )
        let response: BaseResponse<CommentCreateResponse> = try await request(
            CommentEndpoint.postGuestComment(feedId: feedId, body: body, deviceId: deviceId)
        )
        return response.data.id
    }

    public func deleteComment(feedId: Int, commentId: Int) async throws {
        try await request(CommentEndpoint.deleteComment(feedId: feedId, commentId: commentId))
    }

    public func deleteGuestComment(feedId: Int, commentId: Int, password: String) async throws {
        try await request(CommentEndpoint.deleteGuestComment(
            feedId: feedId,
            commentId: commentId,
            body: GuestCommentDeleteRequest(password: password)
        ))
    }

    public func reportComment(feedId: Int, commentId: Int) async throws {
        try await request(CommentEndpoint.reportComment(feedId: feedId, commentId: commentId))
    }
}
