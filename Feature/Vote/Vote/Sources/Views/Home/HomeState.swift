//
//  HomeState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Domain

public enum HomeTab: Hashable {
    case voteFeed
    case hot
    case category(FeedCategory)
    case myVotes

    var title: String {
        switch self {
        case .voteFeed: return "투표 피드"
        case .hot: return "핫플 투표🔥"
        case .category(let category): return category.displayName
        case .myVotes: return "내 투표"
        }
    }

    static let initialVisible: [HomeTab] = [.voteFeed, .hot, .myVotes]

    static func visibleTabs(extraCategories: [FeedCategory]) -> [HomeTab] {
        var seen = Set<FeedCategory>()
        return [.voteFeed, .hot] + extraCategories.filter { seen.insert($0).inserted }.map(HomeTab.category) + [.myVotes]
    }

    var fixedCategory: FeedCategory? {
        guard case .category(let category) = self else { return nil }
        return category
    }
    var showsCategoryFilters: Bool { fixedCategory == nil }
    var showsStatusFilter: Bool { self == .voteFeed || self == .myVotes }
    var showsCreateNudge: Bool { self == .voteFeed || fixedCategory != nil }
}

public enum HomeFilter: String, CaseIterable {
    case all = "전체"
    case ongoing = "진행중 투표"
    case closed = "마감된 투표"

    var status: String? {
        switch self {
        case .all: return nil
        case .ongoing: return "OPEN"
        case .closed: return "CLOSED"
        }
    }
}

public enum VoteLoadingPhase {
    case loading, success, empty, error
}

public struct HomeState {
    public var visibleTabs: [HomeTab] = HomeTab.initialVisible
    public var selectedTab: HomeTab = .voteFeed
    public var selectedFilter: HomeFilter = .all
    public var selectedCategories: Set<FeedCategory> = []
    public var feedPhase: VoteLoadingPhase = .loading
    public var myFeedPhase: VoteLoadingPhase = .loading
    public var feeds: [VoteFeedData] = []
    public var myFeeds: [VoteFeedData] = []
    public var isLoadingMore = false
    public var notificationCount = 0
    public var showsChrome = true
    public var showBanner = false
    public var snackBarEvent = VoteSnackBarEvent()
}
