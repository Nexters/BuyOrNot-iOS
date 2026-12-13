//
//  AppPushPendingStore.swift
//  App
//
//  Created by 문종식 on 8/11/26.
//

import Foundation

/// 외부 알림 진입으로 발생한 대기 중인 앱 이동 목적지를 저장합니다.
final class AppPushPendingStore {
    static let shared = AppPushPendingStore()

    private(set) var pendingDestination: AppPushDestination?

    private init() {}

    func save(userInfo: [AnyHashable: Any]) {
        pendingDestination = AppPushDestination(userInfo: userInfo)
    }

    @discardableResult
    func save(url: URL) -> Bool {
        guard let destination = AppPushDestination(url: url) else {
            return false
        }
        pendingDestination = destination
        return true
    }

    func clear() {
        pendingDestination = nil
    }
}
