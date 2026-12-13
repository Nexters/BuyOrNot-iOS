//
//  HomeReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/05.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import Foundation
import SharedStore

public final class HomeReactor: BaseReactor<HomeAction, HomeMutation, HomeState> {
    private let feedRepository: FeedRepository
    private let notificationStore: any NotificationStoreType
    private let userRepository: UserRepository
    private let reportFeedRepository: ReportFeedRepository
    private let analytics: AnalyticsTracking
    private let homeTabConfigRepository: HomeTabConfigRepository
    private var hasRequestedTabConfiguration = false
    private let navigator: VoteNavigator
    private let mapper: VoteFeedMapper
    private static var hasShownCreateNudge = false
    var canPresentCreateNudge: Bool { !Self.hasShownCreateNudge && currentState.selectedTab.showsCreateNudge && currentState.feedPhase == .success }
    private let pageSize = 10
    private var hotCursor: String?
    private var cursor: Int?
    private var hasMorePages = true
    private var removedFeedIDs: Set<String>
    private var reportedFeedIDs: Set<String>
    private var requestGeneration = 0
    private var myRequestGeneration = 0
    private let feedRequestCancellation = PassthroughSubject<Void, Never>()
    private let myFeedRequestCancellation = PassthroughSubject<Void, Never>()
    private var subscriptions = Set<AnyCancellable>()
    private var pendingVoteOptions: [String: Int] = [:]

    public init(
        feedRepository: FeedRepository,
        notificationStore: any NotificationStoreType,
        userRepository: UserRepository,
        reportFeedRepository: ReportFeedRepository,
        analytics: AnalyticsTracking,
        homeTabConfigRepository: HomeTabConfigRepository,
        argument: Argument
    ) {
        self.feedRepository = feedRepository
        self.notificationStore = notificationStore
        self.userRepository = userRepository
        self.reportFeedRepository = reportFeedRepository
        self.analytics = analytics
        self.homeTabConfigRepository = homeTabConfigRepository
        navigator = argument.navigator
        mapper = VoteFeedMapper(currentUserId: userRepository.getCachedUser()?.id)
        reportedFeedIDs = reportFeedRepository.getReportFeed()?.ids ?? []
        removedFeedIDs = reportedFeedIDs
        var state = HomeState()
        state.notificationCount = notificationStore.unreadCount
        super.init(initialState: state)
        notificationStore.unreadCountPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.send(.notificationCountChanged($0)) }
            .store(in: &subscriptions)
    }

    public override func mutate(action: HomeAction) -> AnyPublisher<HomeMutation, Never> {
        switch action {
        case .didTapComments(let id, let focusInput):
            navigator.navigateToFeedComments(feedId: id, focusInput: focusInput)
        case .refreshComments(let id):
            return VoteEffect.run { [weak self] in
                guard let self else { return [] }
                do {
                    let feed = try await feedRepository.getFeedDetail(feedId: id)
                    return [.updateComments(id, feed.commentCount, feed.latestComment)]
                } catch { return [] }
            }
        case .synchronizeVote(let result, let optionID):
            return Just(.synchronizeVote(result, optionID)).eraseToAnyPublisher()
        case .viewDidLoad:
            return fetchFeeds().merge(with: loadVisibleTabs()).eraseToAnyPublisher()
        case .retry:
            return fetchSelected()
        case .viewWillAppear:
            return VoteEffect.run { [weak self] in
                await self?.notificationStore.refresh(force: true)
                return []
            }
        case .selectTab(let tab):
            guard currentState.visibleTabs.contains(tab), tab != currentState.selectedTab else { return Empty().eraseToAnyPublisher() }
            cancelFeedRequests()
            let effect = tab == .myVotes ? fetchMyFeeds() : fetchFeeds(tab: tab)
            return effect.prepend(.selectTab(tab)).eraseToAnyPublisher()
        case .selectFilter(let filter):
            guard currentState.selectedTab.showsStatusFilter, filter != currentState.selectedFilter else { return Empty().eraseToAnyPublisher() }
            cancelFeedRequests()
            return fetchSelected(filter: filter).prepend(.selectFilter(filter)).eraseToAnyPublisher()
        case .selectCategories(let categories):
            guard currentState.selectedTab.showsCategoryFilters, categories != currentState.selectedCategories else { return Empty().eraseToAnyPublisher() }
            cancelFeedRequests()
            return fetchSelected(categories: categories).prepend(.selectCategories(categories)).eraseToAnyPublisher()
        case .loadMore(let id):
            guard currentState.feeds.last?.id == id, hasMorePages, !currentState.isLoadingMore else {
                return Empty().eraseToAnyPublisher()
            }
            let generation = requestGeneration
            return VoteEffect.run { [weak self] in
                guard let self else { return [] }
                let mutations = await loadNextPage()
                guard !Task.isCancelled, generation == requestGeneration else { return [] }
                return mutations + [.setLoadingMore(false)]
            }
            .prefix(untilOutputFrom: feedRequestCancellation)
            .prepend(.setLoadingMore(true))
            .eraseToAnyPublisher()
        case .setChromeVisible(let visible):
            guard visible != currentState.showsChrome else { return Empty().eraseToAnyPublisher() }
            return Just(.setChromeVisible(visible)).eraseToAnyPublisher()
        case .didCreateVote:
            return fetchFeeds()
                .append(fetchMyFeeds())
                .prepend(.setChromeVisible(true), .selectTab(.myVotes))
                .eraseToAnyPublisher()
        case .createNudgePresented:
            Self.hasShownCreateNudge = true
        case .closeBanner:
            return Just(.hideBanner).eraseToAnyPublisher()
        case .notificationCountChanged(let count):
            return Just(.setNotificationCount(count)).eraseToAnyPublisher()
        case .didTapNotification:
            navigator.navigateToNotification()
        case .didTapProfile:
            navigator.navigateToMyPage()
        case .didTapCreateVote:
            navigator.presentCreateVote()
        case .didCopyShareLink:
            return Just(.snackBar(BNSnackBarItem(text: "링크를 복사했어요."))).eraseToAnyPublisher()
        case .feedViewed(let index):
            analytics.track(name: "feed_viewed", properties: ["first_visible_item_index": index])
        case .feedExited(let seconds, let index):
            analytics.track(name: "feed_exited", properties: ["time_spent_seconds": seconds, "last_visible_item_index": index])
        case .deleteFeed(let id), .reportFeed(let id):
            guard let feedID = Int(id) else { return Empty().eraseToAnyPublisher() }
            let isReport: Bool
            if case .reportFeed = action { isReport = true } else { isReport = false }
            return VoteEffect.run { [weak self] in
                guard let self else { return [] }
                do {
                    if isReport {
                        try await feedRepository.reportVoteFeed(feedId: feedID)
                        reportedFeedIDs.insert(id)
                        reportFeedRepository.saveReportFeed(ReportFeed(ids: reportedFeedIDs))
                    } else {
                        try await feedRepository.deleteVoteFeed(feedId: feedID)
                    }
                    removedFeedIDs.insert(id)
                    var mutations: [HomeMutation] = [.removeFeed(id)]
                    if isReport {
                        mutations.append(.snackBar(BNSnackBarItem(text: "신고가 완료되었습니다.", icon: .completed, color: ColorPalette.red100)))
                    }
                    mutations += await backfill()
                    return mutations
                } catch { return [] }
            }
        case .blockUser(let id, let name):
            return VoteEffect.run { [weak self] in
                guard let self else { return [] }
                do {
                    try await userRepository.blockUser(userId: id)
                    return [.snackBar(BNSnackBarItem(text: "\(name)님이 차단되었어요."))]
                } catch { return [] }
            }
            .flatMap { [weak self] (mutation: HomeMutation) -> AnyPublisher<HomeMutation, Never> in
                guard let self else { return Empty().eraseToAnyPublisher() }
                return fetchFeeds().append(fetchMyFeeds()).prepend(mutation).eraseToAnyPublisher()
            }.eraseToAnyPublisher()
        case .vote(let id, let optionID):
            guard let feedID = Int(id), [0, 1].contains(optionID),
                  let feed = (currentState.feeds + currentState.myFeeds).first(where: { $0.id == id }), feed.canVote, pendingVoteOptions[id] == nil else {
                return Empty().eraseToAnyPublisher()
            }
            return VoteEffect.run { [weak self] in
                guard let self else { return [] }
                do {
                    let result = try await feedRepository.voteFeed(feedId: feedID, choice: optionID == 0 ? .yes : .no)
                    analytics.track(name: "vote_submitted", properties: [
                        "feed_id": feedID,
                        "vote_choice": optionID == 0 ? "YES" : "NO",
                        "feed_category": FeedCategory.allCases.first(where: { $0.displayName == feed.category })?.rawValue ?? feed.category
                    ])
                    return [.applyVote(result, optionID), .snackBar(BNSnackBarItem(
                        text: "투표를 완료했어요!", duration: .seconds(4), imageURL: result.feedImageURL ?? feed.productImageURLs.first,
                        actionTitle: userRepository.getCachedUser()?.socialAccount != nil ? "의견 남기기" : nil,
                        actionID: feedID
                    ))]
                } catch {
                    return [.voteFailed(feed), .snackBar(BNSnackBarItem(text: "투표하지 못했어요. 다시 시도해 주세요."))]
                }
            }.prepend(.beginVote(id, optionID, userRepository.getCachedUser()?.profileImage)).eraseToAnyPublisher()
        }
        return Empty().eraseToAnyPublisher()
    }

    public override func reduce(state: HomeState, mutation: HomeMutation) -> HomeState {
        var state = state
        switch mutation {
        case .setVisibleTabs(let tabs): state.visibleTabs = tabs
        case .setChromeVisible(let visible): state.showsChrome = visible
        case .selectTab(let tab): state.selectedTab = tab
        case .selectFilter(let filter): state.selectedFilter = filter
        case .selectCategories(let categories): state.selectedCategories = categories
        case .setFeedPhase(let phase): state.feedPhase = phase
        case .setMyFeedPhase(let phase): state.myFeedPhase = phase
        case .setFeeds(let feeds): state.feeds = feeds.map(preservingPendingVote); state.feedPhase = .success
        case .setMyFeeds(let feeds): state.myFeeds = feeds.map(preservingPendingVote); state.myFeedPhase = feeds.isEmpty ? .empty : .success
        case .appendFeeds(let feeds):
            var ids = Set(state.feeds.map(\.id))
            for feed in feeds where ids.insert(feed.id).inserted { state.feeds.append(preservingPendingVote(feed)) }
        case .setLoadingMore(let loading): state.isLoadingMore = loading
        case .removeFeed(let id):
            state.feeds.removeAll { $0.id == id }
            state.myFeeds.removeAll { $0.id == id }
            if state.myFeeds.isEmpty { state.myFeedPhase = .empty }
        case .beginVote(let id, let optionID, let profileImageURL):
            pendingVoteOptions[id] = optionID
            state.feeds = state.feeds.map { $0.id == id ? $0.beginningVote(optionID: optionID, profileImageURL: profileImageURL) : $0 }
            state.myFeeds = state.myFeeds.map { $0.id == id ? $0.beginningVote(optionID: optionID, profileImageURL: profileImageURL) : $0 }
        case .voteFailed(let original):
            pendingVoteOptions.removeValue(forKey: original.id)
            state.feeds = state.feeds.map { $0.id == original.id && $0.isSubmittingVote ? $0.restoringVote(from: original) : $0 }
            state.myFeeds = state.myFeeds.map { $0.id == original.id && $0.isSubmittingVote ? $0.restoringVote(from: original) : $0 }
        case .applyVote(let result, let optionID), .synchronizeVote(let result, let optionID):
            let wasPending = pendingVoteOptions.removeValue(forKey: String(result.feedId)) != nil
            let isSynchronized: Bool
            if case .synchronizeVote = mutation { isSynchronized = true } else { isSynchronized = false }
            let hadExistingVote: Bool? = wasPending || isSynchronized ? false : nil
            state.feeds = state.feeds.map { $0.id == String(result.feedId) ? mapper.applying(result, to: $0, selectedOptionId: optionID, hadExistingVote: hadExistingVote) : $0 }
            state.myFeeds = state.myFeeds.map { $0.id == String(result.feedId) ? mapper.applying(result, to: $0, selectedOptionId: optionID, hadExistingVote: hadExistingVote) : $0 }
        case .setNotificationCount(let count): state.notificationCount = count
        case .updateComments(let id, let count, let preview):
            state.feeds = state.feeds.map { $0.id == String(id) ? $0.withComments(count: count, preview: preview) : $0 }
            state.myFeeds = state.myFeeds.map { $0.id == String(id) ? $0.withComments(count: count, preview: preview) : $0 }
        case .hideBanner: state.showBanner = false
        case .snackBar(let item): state.snackBarEvent.id += 1; state.snackBarEvent.item = item
        }
        return state
    }
}

public extension HomeReactor {
    struct Argument {
        let navigator: VoteNavigator
        public init(navigator: VoteNavigator) { self.navigator = navigator }
    }
}

private extension HomeReactor {
    func loadVisibleTabs() -> AnyPublisher<HomeMutation, Never> {
        guard !hasRequestedTabConfiguration else { return Empty().eraseToAnyPublisher() }
        hasRequestedTabConfiguration = true
        return VoteEffect.run { [weak self] in
            guard let self else { return [] }
            let categories = await homeTabConfigRepository.getExtraHomeTabCategories()
            return [.setVisibleTabs(HomeTab.visibleTabs(extraCategories: categories))]
        }
    }

    func cancelFeedRequests() {
        requestGeneration += 1
        myRequestGeneration += 1
        feedRequestCancellation.send(())
        myFeedRequestCancellation.send(())
        cursor = nil
        hotCursor = nil
        hasMorePages = false
    }

    func preservingPendingVote(_ feed: VoteFeedData) -> VoteFeedData {
        guard let optionID = pendingVoteOptions[feed.id], feed.canVote else { return feed }
        return feed.beginningVote(optionID: optionID, profileImageURL: userRepository.getCachedUser()?.profileImage)
    }

    func fetchSelected(filter: HomeFilter? = nil, categories: Set<FeedCategory>? = nil) -> AnyPublisher<HomeMutation, Never> {
        currentState.selectedTab != .myVotes ? fetchFeeds(filter: filter, categories: categories) : fetchMyFeeds(filter: filter, categories: categories)
    }

    func fetchFeeds(tab: HomeTab? = nil, filter: HomeFilter? = nil, categories: Set<FeedCategory>? = nil) -> AnyPublisher<HomeMutation, Never> {
        requestGeneration += 1
        let generation = requestGeneration
        feedRequestCancellation.send(())
        cursor = nil
        hotCursor = nil
        hasMorePages = false
        let tab = tab ?? currentState.selectedTab
        let status = tab.showsStatusFilter ? (filter ?? currentState.selectedFilter).status : nil
        let categories = tab.fixedCategory.map { Set([$0]) } ?? categories ?? currentState.selectedCategories
        let effect: AnyPublisher<HomeMutation, Never> = VoteEffect.run { [weak self] in
            guard let self, !Task.isCancelled, generation == requestGeneration else { return [] }
            do {
                let page: VotePage
                if tab == .hot {
                    let hotPage = try await feedRepository.getHotVoteFeeds(cursor: nil, size: pageSize, category: categoryParameter(categories))
                    guard !Task.isCancelled, generation == requestGeneration else { return [] }
                    hotCursor = hotPage.nextCursor
                    page = VotePage(votes: hotPage.votes, nextCursor: nil, hasNext: hotPage.hasNext)
                } else {
                    page = try await feedRepository.getVoteFeeds(cursor: nil, size: pageSize, feedStatus: status, category: categoryParameter(categories))
                }
                guard !Task.isCancelled, generation == requestGeneration else { return [] }
                cursor = page.nextCursor
                hasMorePages = page.hasNext
                return [HomeMutation.setFeeds(page.votes.filter { !self.removedFeedIDs.contains(String($0.feedId)) }.map { self.mapper.make($0) })]
            } catch { return !Task.isCancelled && generation == requestGeneration ? [.setFeedPhase(.error)] : [] }
        }
        .prefix(untilOutputFrom: feedRequestCancellation)
        .eraseToAnyPublisher()
        let loadingEffect = currentState.isLoadingMore ? effect.prepend(.setLoadingMore(false)).eraseToAnyPublisher() : effect
        return currentState.feedPhase == .success ? loadingEffect : loadingEffect.prepend(.setFeedPhase(.loading)).eraseToAnyPublisher()
    }

    func fetchMyFeeds(filter: HomeFilter? = nil, categories: Set<FeedCategory>? = nil) -> AnyPublisher<HomeMutation, Never> {
        myRequestGeneration += 1
        let generation = myRequestGeneration
        myFeedRequestCancellation.send(())
        let filter = filter ?? currentState.selectedFilter
        let categories = categories ?? currentState.selectedCategories
        let effect: AnyPublisher<HomeMutation, Never> = VoteEffect.run { [weak self] in
            guard let self, !Task.isCancelled, generation == myRequestGeneration else { return [] }
            do {
                let page = try await feedRepository.getMyVoteFeeds(cursor: nil, size: pageSize, feedStatus: filter.status, category: categoryParameter(categories))
                guard !Task.isCancelled, generation == myRequestGeneration else { return [] }
                return [HomeMutation.setMyFeeds(page.votes.filter { !self.removedFeedIDs.contains(String($0.feedId)) }.map { self.mapper.make($0, isMine: true) })]
            } catch { return !Task.isCancelled && generation == myRequestGeneration ? [.setMyFeedPhase(.error)] : [] }
        }
        .prefix(untilOutputFrom: myFeedRequestCancellation)
        .eraseToAnyPublisher()
        let loadingEffect = currentState.isLoadingMore ? effect.prepend(.setLoadingMore(false)).eraseToAnyPublisher() : effect
        return currentState.myFeedPhase == .success ? loadingEffect : loadingEffect.prepend(.setMyFeedPhase(.loading)).eraseToAnyPublisher()
    }

    @MainActor
    func loadNextPage() async -> [HomeMutation] {
        let generation = requestGeneration
        let state = currentState
        guard !Task.isCancelled, hasMorePages else { return [] }
        do {
            let page: VotePage
            if state.selectedTab == .hot {
                let hotPage = try await feedRepository.getHotVoteFeeds(cursor: hotCursor, size: pageSize, category: categoryParameter(state.selectedCategories))
                guard !Task.isCancelled, generation == requestGeneration else { return [] }
                hotCursor = hotPage.nextCursor
                page = VotePage(votes: hotPage.votes, nextCursor: nil, hasNext: hotPage.hasNext)
            } else {
                let categories = state.selectedTab.fixedCategory.map { Set([$0]) } ?? state.selectedCategories
                let status = state.selectedTab.showsStatusFilter ? state.selectedFilter.status : nil
                page = try await feedRepository.getVoteFeeds(cursor: cursor, size: pageSize, feedStatus: status, category: categoryParameter(categories))
            }
            guard !Task.isCancelled, generation == requestGeneration else { return [] }
            cursor = page.nextCursor
            hasMorePages = page.hasNext
            return [.appendFeeds(page.votes.filter { !removedFeedIDs.contains(String($0.feedId)) }.map { mapper.make($0) })]
        } catch { return [] }
    }

    @MainActor
    func backfill() async -> [HomeMutation] {
        guard hasMorePages, !currentState.isLoadingMore else { return [] }
        let generation = requestGeneration
        var result: [HomeMutation] = []
        while hasMorePages, !Task.isCancelled, generation == requestGeneration {
            let previousCursor = hotCursor ?? cursor.map(String.init)
            let page = await loadNextPage()
            result += page
            if case .appendFeeds(let feeds) = page.first, !feeds.isEmpty { break }
            if (hotCursor ?? cursor.map(String.init)) == previousCursor { break }
        }
        return !Task.isCancelled && generation == requestGeneration ? result : []
    }

    func categoryParameter(_ categories: Set<FeedCategory>) -> String? {
        categories.isEmpty ? nil : categories.map(\.rawValue).joined(separator: ",")
    }
}
