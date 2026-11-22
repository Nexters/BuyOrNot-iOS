//
//  CommentResponse+Extension.swift
//  Service
//
//  Created by 문종식 on 2026/10/11.
//

import Domain
import Foundation

extension CommentPageResponse {
    func toDomain() throws -> CommentPage {
        CommentPage(
            comments: try content.map { try $0.toDomain() },
            nextCursor: nextCursor,
            hasNext: hasNext
        )
    }
}

extension CommentResponse {
    func toDomain() throws -> Comment {
        let type: CommentAuthorType = switch authorType {
        case .member: .member
        case .guest: .guest
        }
        let choice: VoteChoice? = voteChoice.map {
            switch $0 {
            case .yes: .yes
            case .no: .no
            }
        }
        return Comment(
            id: id,
            authorType: type,
            nickname: nickname,
            profileImage: profileImage,
            content: content,
            isMine: isMine,
            isAuthor: isAuthor,
            voteChoice: choice,
            createdAt: try creationDateComponents(),
            replies: try (replies ?? []).map { try $0.toDomain() },
            replyCount: replyCount, likeCount: likeCount ?? 0, isLiked: isLiked ?? false
        )
    }

    private func creationDateComponents() throws -> DateComponents {
        // 시간대 없는 날짜 문자열을 한국 시간으로 해석합니다.
        // DateComponents에도 같은 시간대를 저장해 실제 시각으로 변환할 때 유지합니다.
        let isoFormatter = ISO8601DateFormatter()
        for options: ISO8601DateFormatter.Options in [[.withInternetDateTime, .withFractionalSeconds], [.withInternetDateTime]] {
            isoFormatter.formatOptions = options
            if let date = isoFormatter.date(from: createdAt) {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
                return calendar.dateComponents([.timeZone, .year, .month, .day, .hour, .minute, .second], from: date)
            }
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "Asia/Seoul")
        formatter.isLenient = false
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSSSSSSSS", "yyyy-MM-dd'T'HH:mm:ss"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: createdAt) {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = formatter.timeZone
                return calendar.dateComponents([.timeZone, .year, .month, .day, .hour, .minute, .second], from: date)
            }
        }
        throw DecodingError.dataCorrupted(.init(
            codingPath: [],
            debugDescription: "Invalid comment createdAt: \(createdAt)"
        ))
    }
}
