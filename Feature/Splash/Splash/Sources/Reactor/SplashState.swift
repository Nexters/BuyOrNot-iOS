//
//  SplashState.swift
//  Splash
//
//  Created by 문종식 on 2026/09/25.
//

import Core
import Foundation

public struct SplashState {
    let alert: AlertConfig<SplashAction>?
    let appStoreURL: URL?
    let shouldCompleteSplashAfterOpeningAppStore: Bool

    public init() {
        self.init(
            alert: nil,
            appStoreURL: nil,
            shouldCompleteSplashAfterOpeningAppStore: false
        )
    }

    private init(
        alert: AlertConfig<SplashAction>?,
        appStoreURL: URL?,
        shouldCompleteSplashAfterOpeningAppStore: Bool
    ) {
        self.alert = alert
        self.appStoreURL = appStoreURL
        self.shouldCompleteSplashAfterOpeningAppStore = shouldCompleteSplashAfterOpeningAppStore
    }

    /// 인자를 생략하거나 nil이면 기존 값을 유지하고, .some(nil)이면 Optional 값을 제거합니다.
    func copyWith(
        alert: AlertConfig<SplashAction>?? = nil,
        appStoreURL: URL?? = nil,
        shouldCompleteSplashAfterOpeningAppStore: Bool? = nil
    ) -> SplashState {
        SplashState(
            alert: alert ?? self.alert,
            appStoreURL: appStoreURL ?? self.appStoreURL,
            shouldCompleteSplashAfterOpeningAppStore:
                shouldCompleteSplashAfterOpeningAppStore ?? self.shouldCompleteSplashAfterOpeningAppStore
        )
    }
}
