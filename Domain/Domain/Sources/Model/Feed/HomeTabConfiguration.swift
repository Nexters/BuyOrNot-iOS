//
//  HomeTabConfiguration.swift
//  Domain
//
//  Created by 문종식 on 2026/12/11.
//

import Foundation

public struct HomeTabConfiguration {
    public let extraCategories: [FeedCategory]

    public init(remoteValue: String) {
        var seen = Set<FeedCategory>()
        extraCategories = remoteValue.split(separator: ",").compactMap { value in
            guard let category = FeedCategory(rawValue: value.trimmingCharacters(in: .whitespacesAndNewlines)),
                  seen.insert(category).inserted else { return nil }
            return category
        }
    }
}
