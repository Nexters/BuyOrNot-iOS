//
//  CommentFailure.swift
//  Domain
//
//  Created by 문종식 on 2026/10/11.
//

public enum CommentErrorCode: String {
    case closedFeed = "COMMENT_003"
    case notFound = "COMMENT_004"
    case selfReport = "COMMENT_008"
    case alreadyReported = "COMMENT_009"
    case rateLimited = "COMMENT_010"
    case profanity = "COMMENT_011"
    case profanityBlocked = "COMMENT_012"

    public var blocksUnchangedSubmission: Bool {
        switch self {
        case .rateLimited, .profanity, .profanityBlocked: return true
        default: return false
        }
    }
}

public struct CommentFailure: Error {
    public let code: CommentErrorCode
    public let message: String

    public init(code: CommentErrorCode, message: String) {
        self.code = code
        self.message = message
    }
}
