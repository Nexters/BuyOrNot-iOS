//
//  CommentNetworkTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/11.
//

import Domain
import Foundation
import XCTest
@testable import Service

final class CommentNetworkTests: XCTestCase {
    func testCommentTimestampsAcceptKoreanLocalAndISOOffsets() throws {
        let dates = ["2026-10-11T15:00:00", "2026-10-11T15:00:00.123456", "2026-10-11T06:00:00Z", "2026-10-11T15:00:00+09:00"]
        let mapped = try dates.map { timestamp in
            let payload: [String: Any] = ["id": 1, "authorType": "MEMBER", "nickname": "작성자", "content": "의견", "isMine": true, "isAuthor": false, "createdAt": timestamp]
            let data = try JSONSerialization.data(withJSONObject: payload)
            return try JSONDecoder().decode(CommentResponse.self, from: data).toDomain()
        }
        XCTAssertTrue(mapped.allSatisfy { $0.createdAt.hour == 15 && $0.createdAt.day == 11 })
        let datesInCalendar = mapped.compactMap { Calendar.current.date(from: $0.createdAt) }
        XCTAssertEqual(datesInCalendar.count, 4)
        XCTAssertEqual(Set(datesInCalendar).count, 1)
    }

    func testDomainCommentErrorsSurviveRepositoryBoundary() async {
        let client = FailingCommentClient()
        let repository = CommentRepositoryImpl(apiClient: client)
        do {
            _ = try await repository.postComment(feedId: 42, content: "의견")
            XCTFail("Expected moderation failure")
        } catch let failure as CommentFailure {
            XCTAssertEqual(failure.code, .profanity)
            XCTAssertEqual(failure.message, "입력 내용을 수정해 주세요.")
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        do {
            try await repository.deleteComment(feedId: 42, commentId: 1)
            XCTFail("Expected domain failure")
        } catch let failure as CommentFailure {
            XCTAssertEqual(failure.code, .profanity)
        } catch { XCTFail("Unexpected error: \(error)") }
    }

    func testHTTPModerationFailurePreservesServerCodeAndMessage() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CommentErrorURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let client = NetworkClient(session: session)
        do {
            try await client.request(CommentTestEndpoint())
            XCTFail("Expected HTTP failure")
        } catch NetworkError.commentFailure(let failure) {
            XCTAssertEqual(failure.code, .rateLimited)
            XCTAssertEqual(failure.message, "잠시 후 다시 의견을 남겨주세요.")
        }
    }

    func testVoteCompletionThumbnailComesFromServerResponse() throws {
        let payload = """
        {"feedId":42,"choice":"YES","yesCount":1,"noCount":0,"totalCount":1,"myProfileImage":"","feedImageUrl":"https://cdn.example.test/thumbnail.jpg"}
        """
        let result = try XCTUnwrap(JSONDecoder().decode(VoteResultResponse.self, from: Data(payload.utf8)).toDomain())
        XCTAssertEqual(result.feedImageURL, "https://cdn.example.test/thumbnail.jpg")
    }

    func testFeedResponseMapsCommentCountAndPreview() throws {
        let payload = """
        {"feedId":42,"content":"내용","price":100,"category":"ETC","yesCount":1,"noCount":0,"totalCount":1,"feedStatus":"OPEN","images":[],"author":{"userId":1,"nickname":"작성자","profileImage":""},"createdAt":"2026-10-11T06:00:00Z","commentCount":120,"latestComment":{"authorType":"GUEST","nickname":"비회원","content":"최신 의견","isAuthor":false,"voteChoice":"NO"}}
        """
        let feed = try JSONDecoder().decode(FeedsResponse.self, from: Data(payload.utf8)).toDomain()
        XCTAssertEqual(feed.commentCount, 120)
        XCTAssertEqual(feed.latestComment?.content, "최신 의견")
        XCTAssertEqual(feed.latestComment?.authorType, .guest)
        XCTAssertEqual(feed.latestComment?.voteChoice, .no)
    }
}

private final class FailingCommentClient: NetworkClientProtocol {
    func request<T: Decodable>(_ endpoint: Endpoint) async throws -> T {
        throw NetworkError.commentFailure(CommentFailure(code: .profanity, message: "입력 내용을 수정해 주세요."))
    }
    func request(_ endpoint: Endpoint) async throws {
        throw NetworkError.commentFailure(CommentFailure(code: .profanity, message: "입력 내용을 수정해 주세요."))
    }
}

private struct CommentTestEndpoint: Endpoint {
    let baseURL: String? = "https://comments.example.test"
    let path = "/comments"
    let method: HTTPMethod = .post
}

private final class CommentErrorURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let url = request.url, let response = HTTPURLResponse(url: url, statusCode: 429, httpVersion: nil, headerFields: nil) else { return }
        let data = Data("{\"status\":429,\"errorCode\":\"COMMENT_010\",\"message\":\"잠시 후 다시 의견을 남겨주세요.\"}".utf8)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

extension CommentNetworkTests {
    func testRepliesDecodeWithoutVoteChoiceOrNestedReplyFields() throws {
        let payload = """
        {"content":[{"id":2,"parentId":1,"authorType":"MEMBER","nickname":"답글 작성자","content":"답글","isMine":true,"isAuthor":false,"createdAt":"2026-11-05T12:00:00"}],"nextCursor":2,"hasNext":true}
        """
        let page = try JSONDecoder().decode(CommentPageResponse.self, from: Data(payload.utf8)).toDomain()
        XCTAssertEqual(page.comments.first?.id, 2)
        XCTAssertNil(page.comments.first?.voteChoice)
        XCTAssertEqual(page.comments.first?.replies.count, 0)
        XCTAssertTrue(page.hasNext)
        XCTAssertEqual(page.nextCursor, 2)
    }

    func testFeedDeadlineParsesKoreanLocalTimeAsAnAbsoluteInstant() throws {
        let payload = """
        {"feedId":42,"content":"내용","price":100,"category":"ETC","yesCount":1,"noCount":0,"totalCount":1,"feedStatus":"OPEN","images":[],"author":{"userId":1,"nickname":"작성자","profileImage":""},"createdAt":"2026-11-03T12:00:00","voteClosedAt":"2026-11-05T12:00:00"}
        """
        let vote = try JSONDecoder().decode(FeedsResponse.self, from: Data(payload.utf8)).toDomain()
        let expected = ISO8601DateFormatter().date(from: "2026-11-05T03:00:00Z")
        XCTAssertEqual(vote.voteClosedAt, expected)
    }
    func testHotCursorPreservesVoteCountAndFeedID() throws {
        let payload = """
        {"content":[],"nextCursor":"120_42","hasNext":true}
        """
        let page = try JSONDecoder().decode(HotFeedPageResponse.self, from: Data(payload.utf8))
        XCTAssertEqual(page.nextCursor, "120_42")
        let endpoint = FeedEndpoint.getHotFeeds(cursor: page.nextCursor, size: 10, category: "ETC")
        XCTAssertEqual(endpoint.path, "/api/v2/feeds/hot")
        XCTAssertEqual(endpoint.queryParameters?["cursor"] as? String, "120_42")
    }
}

extension CommentNetworkTests {
    func testCommentLikeFieldsAndEndpoints() throws {
        let payload = """
        {"id":1,"authorType":"MEMBER","nickname":"작성자","content":"의견","isMine":false,"isAuthor":false,"createdAt":"2026-11-08T12:00:00","likeCount":120,"isLiked":true,"replyCount":3}
        """
        let comment = try JSONDecoder().decode(CommentResponse.self, from: Data(payload.utf8)).toDomain()
        XCTAssertEqual(comment.likeCount, 120)
        XCTAssertTrue(comment.isLiked)
        XCTAssertEqual(comment.replyCount, 3)
        let endpoint = CommentLikeEndpoint.set(feedId: 42, commentId: 1, isLiked: true)
        XCTAssertEqual(endpoint.path, "/api/v1/feeds/42/comments/1/likes")
        XCTAssertEqual(endpoint.method, .post)
        XCTAssertEqual(CommentLikeEndpoint.set(feedId: 42, commentId: 1, isLiked: false).method, .delete)
    }
}
