//
//  HomeTabConfigRepository.swift
//  Domain
//
//  Created by 문종식 on 2026/12/11.
//

public protocol HomeTabConfigRepository {
    func getExtraHomeTabCategories() async -> [FeedCategory]
}
