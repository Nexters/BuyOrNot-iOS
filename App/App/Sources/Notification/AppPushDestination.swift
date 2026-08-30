//
//  AppPushDestination.swift
//  App
//
//  Created by 문종식 on 7/31/26.
//

import Foundation

/// 푸시나 딥링크로부터 해석된 앱 내부 이동 목적지를 나타냅니다.
enum AppPushDestination {
    case home
    case notification
    case createVote
    case feedDetail(feedId: Int)

    init?(url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.query == nil,
              components.fragment == nil,
              let feedId = Self.feedId(from: components) else {
            return nil
        }
        self = .feedDetail(feedId: feedId)
    }

    init?(userInfo: [AnyHashable: Any]) {
        if let screen = AppPushScreen(userInfo: userInfo) {
            switch screen {
            case .home:
                self = .home
            case .feedCreate:
                self = .createVote
            case .feedDetail:
                guard let feedId = Self.feedId(from: userInfo) else {
                    return nil
                }
                self = .feedDetail(feedId: feedId)
            case .notifications:
                self = .notification
            }
            return
        }

        if let feedId = Self.feedId(from: userInfo) {
            self = .feedDetail(feedId: feedId)
            return
        }

        return nil
    }

    var userInfo: [AnyHashable: Any] {
        switch self {
        case .home:
            ["screen": AppPushScreen.home.rawValue]
        case .notification:
            ["screen": AppPushScreen.notifications.rawValue]
        case .createVote:
            ["screen": AppPushScreen.feedCreate.rawValue]
        case .feedDetail(let feedId):
            [
                "screen": AppPushScreen.feedDetail.rawValue,
                "feedId": String(feedId)
            ]
        }
    }

    private static func feedId(from userInfo: [AnyHashable: Any]) -> Int? {
        if let feedId = userInfo["feedId"] as? Int {
            return feedId
        }
        if let feedId = userInfo["feedId"] as? String {
            return Int(feedId)
        }
        return nil
    }

    private static func feedId(from path: String) -> Int? {
        guard path.range(of: #"^/[0-9]+$"#, options: .regularExpression) != nil,
              let feedId = Int(String(path.dropFirst())),
              feedId > 0 else {
            return nil
        }
        return feedId
    }

    private static func feedId(from components: URLComponents) -> Int? {
        let scheme = components.scheme?.lowercased()
        let host = components.host?.lowercased()

        switch (scheme, host) {
        case ("buy-or-not", "feed"):
            return feedId(from: components.path)
        case ("https", "buy-or-not.com"):
            guard components.path.hasPrefix("/feed/") else { return nil }
            return feedId(from: String(components.path.dropFirst("/feed".count)))
        default:
            return nil
        }
    }
}

private enum AppPushScreen: String {
    case home = "HOME"
    case feedDetail = "FEED_DETAIL"
    case feedCreate = "FEED_CREATE"
    case notifications = "NOTIFICATIONS"

    init?(userInfo: [AnyHashable: Any]) {
        guard let value = userInfo["screen"] as? String else {
            return nil
        }
        self.init(rawValue: value)
    }
}
