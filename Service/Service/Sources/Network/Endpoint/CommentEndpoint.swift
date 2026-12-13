//
//  CommentEndpoint.swift
//  Service
//
//  Created by 문종식 on 2026/10/11.
//

import Domain

enum CommentEndpoint: Endpoint {
    case getComments(feedId: Int, cursor: Int?, size: Int?, sort: CommentSort)
    case postComment(feedId: Int, body: CommentCreateRequest)
    case postGuestComment(feedId: Int, body: GuestCommentCreateRequest, deviceId: String?)
    case deleteComment(feedId: Int, commentId: Int)
    case deleteGuestComment(feedId: Int, commentId: Int, body: GuestCommentDeleteRequest)
    case reportComment(feedId: Int, commentId: Int)

    private var feedId: Int {
        switch self {
        case .getComments(let feedId, _, _, _),
             .postComment(let feedId, _),
             .postGuestComment(let feedId, _, _),
             .deleteComment(let feedId, _),
             .deleteGuestComment(let feedId, _, _),
             .reportComment(let feedId, _):
            return feedId
        }
    }

    var path: String {
        let prefix = version.path + "/feeds/\(feedId)/comments"
        switch self {
        case .getComments, .postComment:
            return prefix
        case .postGuestComment:
            return prefix + "/guest"
        case .deleteComment(_, let commentId):
            return prefix + "/\(commentId)"
        case .deleteGuestComment(_, let commentId, _):
            return prefix + "/\(commentId)/guest"
        case .reportComment(_, let commentId):
            return prefix + "/\(commentId)/report"
        }
    }

    var method: HTTPMethod {
        switch self {
        case .getComments: return .get
        case .postComment, .postGuestComment, .reportComment: return .post
        case .deleteComment, .deleteGuestComment: return .delete
        }
    }

    var headers: [String: String]? {
        var headers = ["Content-Type": "application/json"]
        if case .postGuestComment(_, _, let deviceId) = self, let deviceId {
            headers["X-Device-Id"] = deviceId
        }
        return headers
    }

    var queryParameters: [String: Any]? {
        guard case .getComments(_, let cursor, let size, let sort) = self else {
            return nil
        }
        let sortValue: String = switch sort {
        case .registered: "REGISTERED"
        case .latest: "LATEST"
        }
        var parameters: [String: Any] = ["sort": sortValue]
        if let cursor { parameters["cursor"] = cursor }
        if let size { parameters["size"] = size }
        return parameters
    }

    var body: (any Encodable)? {
        switch self {
        case .postComment(_, let body): return body
        case .postGuestComment(_, let body, _): return body
        case .deleteGuestComment(_, _, let body): return body
        case .getComments, .deleteComment, .reportComment: return nil
        }
    }
}

enum ReplyEndpoint: Endpoint {
    case list(feedId: Int, commentId: Int, cursor: Int?, size: Int?)
    case create(feedId: Int, commentId: Int, content: String)
    var path: String {
        switch self {
        case .list(let feedId, let commentId, _, _), .create(let feedId, let commentId, _):
            return version.path + "/feeds/\(feedId)/comments/\(commentId)/replies"
        }
    }
    var method: HTTPMethod { if case .list = self { return .get }; return .post }
    var queryParameters: [String: Any]? {
        guard case .list(_, _, let cursor, let size) = self else { return nil }
        var params: [String: Any] = [:]
        if let cursor { params["cursor"] = cursor }
        if let size { params["size"] = size }
        return params
    }
    var body: (any Encodable)? {
        if case .create(_, _, let content) = self { return CommentCreateRequest(content: content) }
        return nil
    }
}

enum CommentLikeEndpoint: Endpoint {
    case set(feedId: Int, commentId: Int, isLiked: Bool)
    var path: String {
        switch self {
        case .set(let feedId, let commentId, _):
            return version.path + "/feeds/\(feedId)/comments/\(commentId)/likes"
        }
    }
    var method: HTTPMethod {
        switch self { case .set(_, _, let isLiked): return isLiked ? .post : .delete }
    }
}
