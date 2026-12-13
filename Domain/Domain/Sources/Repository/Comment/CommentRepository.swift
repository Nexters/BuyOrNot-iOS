//
//  CommentRepository.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

public protocol CommentRepository {
    func setCommentLike(feedId: Int, commentId: Int, isLiked: Bool) async throws -> CommentLikeState
    func getReplies(feedId: Int, commentId: Int, cursor: Int?, size: Int?) async throws -> CommentPage
    func postReply(feedId: Int, commentId: Int, content: String) async throws -> Int
    /// cursor와 size가 nil이면 첫 페이지와 서버 기본 페이지 크기를 사용합니다.
    func getComments(feedId: Int, cursor: Int?, size: Int?, sort: CommentSort) async throws -> CommentPage
    func postComment(feedId: Int, content: String) async throws -> Int
    func postGuestComment(feedId: Int, info: GuestCommentCreateInfo, deviceId: String?) async throws -> Int
    func deleteComment(feedId: Int, commentId: Int) async throws
    func deleteGuestComment(feedId: Int, commentId: Int, password: String) async throws
    func reportComment(feedId: Int, commentId: Int) async throws
}
