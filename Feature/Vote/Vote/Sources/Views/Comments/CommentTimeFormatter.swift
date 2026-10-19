//
//  CommentTimeFormatter.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Foundation

enum CommentTimeFormatter {
    static func text(_ components: DateComponents, now: Date = Date()) -> String {
        guard let date = Calendar.current.date(from: components) else {
            return ""
        }
        if date > now {
            let days = Int(date.timeIntervalSince(now)) / 86400
            return days == 0 ? "오늘 종료 예정" : "\(days)일 후 종료"
        }
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 60 {
            return "방금 전"
        }
        if seconds < 3600 {
            return "\(seconds / 60)분 전"
        }
        if seconds < 86400 {
            return "\(seconds / 3600)시간 전"
        }
        if seconds < 604800 {
            return "\(seconds / 86400)일 전"
        }
        if seconds < 1209600 {
            return "1주 전"
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.M.d"
        return formatter.string(from: date)
    }
}
