//
//  HomeState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Domain

public enum HomeTab: String, CaseIterable {
    case voteFeed = "투표 피드"
    case hot = "핫플 투표🔥"
    case chiikawa = "치이카와"
    case myVotes = "내 투표"

    var fixedCategory: FeedCategory? { self == .chiikawa ? .chiikawa : nil }
    var showsCategoryFilters: Bool { self != .chiikawa }
    var showsStatusFilter: Bool { self == .voteFeed || self == .myVotes }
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
