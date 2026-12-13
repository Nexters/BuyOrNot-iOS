//
//  HomeTabConfigRepositoryImpl.swift
//  Service
//
//  Created by 문종식 on 2026/12/11.
//

import Domain
import FirebaseRemoteConfig
import Foundation

public final class HomeTabConfigRepositoryImpl: HomeTabConfigRepository {
    private enum Configuration {
        static let extraTabsKey = "ios_home_extra_tabs"
        static let defaultExtraTabs = ""
    }

    private let remoteConfig: RemoteConfig

    public init() {
        remoteConfig = .remoteConfig()
        remoteConfig.setDefaults([Configuration.extraTabsKey: Configuration.defaultExtraTabs as NSString])
    }

    public func getExtraHomeTabCategories() async -> [FeedCategory] {
        // Fetch 실패 시에도 마지막으로 활성화된 값 또는 기본값을 사용한다.
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            remoteConfig.fetchAndActivate { _, _ in
                continuation.resume()
            }
        }
        let value = remoteConfig.configValue(forKey: Configuration.extraTabsKey).stringValue
        return HomeTabConfiguration(remoteValue: value).extraCategories
    }
}
