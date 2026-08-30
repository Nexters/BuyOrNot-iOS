//
//  HomeViewModel.swift
//  Vote
//
//  Created by 이조은 on 2/21/26.
//

import Combine
import Core
import DesignSystem
import Domain
import SwiftUI

public final class HomeViewModel: ObservableObject {
    private let feedRepository: FeedRepository
    private let notificationStore: any NotificationStoreType
    private let userRepository: UserRepository
    private let reportFeedRepository: ReportFeedRepository
    private let analytics: AnalyticsTracking
    private let navigator: VoteNavigator
    private let currentUserId: Int?
    private let pageSize = 10
    private var anyCancellable = Set<AnyCancellable>()

    @Published var voteFeedState: VoteFeedState = .loading
    @Published var feeds: [VoteFeedData] = []
    @Published var selectedFilter: FeedFilter = .all
    @Published var selectedCategories: Set<FeedCategory> = []
    @Published var isLoadingMore: Bool = false

    @Published var myVoteState: MyVoteState = .loading
    @Published var myFeeds: [VoteFeedData] = []
    @Published var snackBar = BNSnackBarManager()
    
    @Published var notificationCount = 0

    private var cursor: Int?
    private var hasMorePages: Bool = true
    private var removedFeedIds: Set<String> = []
    private var reportedFeedIds: Set<String> = []

    public init(
        feedRepository: FeedRepository,
        notificationStore: any NotificationStoreType,
        userRepository: UserRepository,
        reportFeedRepository: ReportFeedRepository,
        analytics: AnalyticsTracking,
        argument: HomeViewModel.Argument
    ) {
        self.feedRepository = feedRepository
        self.notificationStore = notificationStore
        self.userRepository = userRepository
        self.reportFeedRepository = reportFeedRepository
        self.analytics = analytics
        self.navigator = argument.navigator
        self.currentUserId = userRepository.getCachedUser()?.id
        self.reportedFeedIds = reportFeedRepository.getReportFeed()?.ids ?? []
        self.removedFeedIds = reportedFeedIds
        bindNotificationStore()
    }

    func trackFeedViewed(firstVisibleItemIndex: Int) {
        analytics.track(
            name: "feed_viewed",
            properties: ["first_visible_item_index": firstVisibleItemIndex]
        )
    }

    func trackFeedExited(timeSpentSeconds: Float, lastVisibleItemIndex: Int) {
        analytics.track(
            name: "feed_exited",
            properties: [
                "time_spent_seconds": timeSpentSeconds,
                "last_visible_item_index": lastVisibleItemIndex,
            ]
        )
    }

    func didTapNotification() {
        navigator.navigateToNotification()
    }

    func didTapProfile() {
        guardAuthenticated {
            navigator.navigateToMyPage()
        }
    }

    func didTapLogin() {
        navigator.navigateToLogin()
    }

    func didTapCreateVote() {
        guardAuthenticated {
            navigator.presentCreateVote()
        }
    }

    var isAuthenticated: Bool {
        currentUserId != nil
    }

    @MainActor
    func refreshNotifications(force: Bool = true) async {
        guard isAuthenticated else {
            await notificationStore.clear()
            return
        }
        await notificationStore.refresh(force: force)
    }

    @MainActor
    func fetchFeeds() async {
        cursor = nil
        hasMorePages = true
        if voteFeedState != .success {
            voteFeedState = .loading
        }
        do {
            let page = try await feedRepository.getVoteFeeds(
                cursor: nil,
                size: pageSize,
                feedStatus: feedStatusParam(for: selectedFilter),
                category: categoryParam()
            )
            feeds = page.votes
                .filter { removedFeedIds.contains(String($0.feedId)) == false }
                .map { toVoteFeedData($0) }
            cursor = page.nextCursor
            hasMorePages = page.hasNext
            voteFeedState = .success
        } catch {
#if DEBUG
            print("[HomeViewModel] fetchFeeds error: \(error)")
#endif
            voteFeedState = .error
        }
    }

    @MainActor
    func fetchMoreIfNeeded(currentFeedId: String) async {
        guard let lastFeed = feeds.last,
              currentFeedId == lastFeed.id,
              hasMorePages,
              !isLoadingMore else { return }

        isLoadingMore = true
        do {
            let page = try await feedRepository.getVoteFeeds(
                cursor: cursor,
                size: pageSize,
                feedStatus: feedStatusParam(for: selectedFilter),
                category: categoryParam()
            )
            appendUniqueFeeds(
                page.votes
                    .filter { removedFeedIds.contains(String($0.feedId)) == false }
                    .map { toVoteFeedData($0) }
            )
            cursor = page.nextCursor
            hasMorePages = page.hasNext
        } catch {
            // TODO: 추가 로드 실패 스낵바 추가
        }
        isLoadingMore = false
    }

    @MainActor
    func applyFilter(_ filter: FeedFilter) async {
        selectedFilter = filter
        await fetchFeeds()
    }

    @MainActor
    func deleteFeed(feedId: String) async {
        guard let id = Int(feedId) else { return }
        do {
            try await feedRepository.deleteVoteFeed(feedId: id)
            removedFeedIds.insert(feedId)
            feeds.removeAll { $0.id == feedId }
            myFeeds.removeAll { $0.id == feedId }
            if myFeeds.isEmpty {
                myVoteState = .empty
            }
            await backfillFeedIfNeeded()
        } catch {
#if DEBUG
            print("[HomeViewModel] deleteFeed error: \(error)")
#endif
        }
    }

    @MainActor
    func reportFeed(feedId: String) async {
        guard let id = Int(feedId) else { return }
        do {
            try await feedRepository.reportVoteFeed(feedId: id)
            let item = BNSnackBarItem(
                text: "신고가 완료되었습니다.",
                icon: .completed,
                color: ColorPalette.red100
            )
            snackBar.addItem(item)
            removedFeedIds.insert(feedId)
            reportedFeedIds.insert(feedId)
            reportFeedRepository.saveReportFeed(
                ReportFeed(ids: reportedFeedIds)
            )
            feeds.removeAll { $0.id == feedId }
            myFeeds.removeAll { $0.id == feedId }
            if myFeeds.isEmpty {
                myVoteState = .empty
            }
            await backfillFeedIfNeeded()
        } catch {
#if DEBUG
            print("[HomeViewModel] reportFeed error: \(error)")
#endif
        }
    }

    @MainActor
    func blockUser(userId: Int, userName: String) async {
        do {
            try await userRepository.blockUser(userId: userId)
            let item = BNSnackBarItem(
                text: "\(userName)님이 차단되었어요."
            )
            snackBar.addItem(item)
            await fetchFeeds()
            await fetchMyFeeds()
        } catch {
#if DEBUG
            print("[HomeViewModel] blockUser error: \(error)")
#endif
        }
    }

    @MainActor
    func vote(feedId: String, optionId: Int) async {
        guard let id = Int(feedId),
              let choice = voteChoice(for: optionId) else { return }
        guard let targetFeed = feeds.first(where: { $0.id == feedId }) ?? myFeeds.first(where: { $0.id == feedId }) else {
            return
        }
        do {
            let result = try await submitVote(feedId: id, choice: choice)
            applyVoteResult(result, selectedOptionId: optionId)
            analytics.track(
                name: "vote_submitted",
                properties: [
                    "feed_id": id,
                    "vote_choice": optionId == 0 ? "YES" : "NO",
                    "feed_category": feedCategoryName(from: targetFeed.category),
                ]
            )
        } catch {
#if DEBUG
            print("[HomeViewModel] vote error: \(error)")
#endif
        }
    }

    @MainActor
    func fetchMyFeeds() async {
        if myVoteState != .success {
            myVoteState = .loading
        }
        do {
            let page = try await feedRepository.getMyVoteFeeds(
                cursor: nil,
                size: pageSize,
                feedStatus: feedStatusParam(for: selectedFilter),
                category: categoryParam()
            )
            let filteredVotes = page.votes.filter {
                removedFeedIds.contains(String($0.feedId)) == false
            }
            if filteredVotes.isEmpty {
                myFeeds = []
                myVoteState = .empty
            } else {
                myFeeds = filteredVotes.map { toVoteFeedData($0, isMine: true) }
                myVoteState = .success
            }
        } catch {
#if DEBUG
            print("[HomeViewModel] fetchMyFeeds error: \(error)")
#endif
            myVoteState = .error
        }
    }

    @MainActor
    private func backfillFeedIfNeeded() async {
        guard hasMorePages, isLoadingMore == false else {
            return
        }
        isLoadingMore = true
        defer { isLoadingMore = false }

        while hasMorePages {
            do {
                let page = try await feedRepository.getVoteFeeds(
                    cursor: cursor,
                    size: pageSize,
                    feedStatus: feedStatusParam(for: selectedFilter),
                    category: categoryParam()
                )
                cursor = page.nextCursor
                hasMorePages = page.hasNext

                let newFeeds = page.votes
                    .filter { removedFeedIds.contains(String($0.feedId)) == false }
                    .map { toVoteFeedData($0) }
                appendUniqueFeeds(newFeeds)

                if newFeeds.isEmpty == false {
                    break
                }
            } catch {
                break
            }
        }
    }

    private func appendUniqueFeeds(_ items: [VoteFeedData]) {
        guard items.isEmpty == false else { return }
        var existingFeedIds = Set(feeds.map(\.id))
        for item in items where existingFeedIds.contains(item.id) == false {
            feeds.append(item)
            existingFeedIds.insert(item.id)
        }
    }

    private func guardAuthenticated(_ action: () -> Void) {
        guard userRepository.getCachedUser() != nil else {
            navigator.navigateToLogin()
            return
        }
        action()
    }

    private func bindNotificationStore() {
        notificationCount = isAuthenticated ? notificationStore.unreadCount : 0

        notificationStore.unreadCountPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] unreadCount in
                guard let self else { return }
                self.notificationCount = self.isAuthenticated ? unreadCount : 0
            }
            .store(in: &anyCancellable)
    }

    private func feedStatusParam(for filter: FeedFilter) -> String? {
        switch filter {
        case .all: return nil
        case .ongoing: return "OPEN"
        case .closed: return "CLOSED"
        }
    }

    private func categoryParam() -> String? {
        selectedCategories.isEmpty ? nil : selectedCategories.map(\.rawValue).joined(separator: ",")
    }

    private func feedCategoryName(from displayName: String) -> String {
        FeedCategory.allCases.first(where: { $0.displayName == displayName })?.rawValue ?? displayName
    }

    private func voteChoice(for optionId: Int) -> VoteChoice? {
        switch optionId {
        case 0: return .yes
        case 1: return .no
        default: return nil
        }
    }

    private func submitVote(feedId: Int, choice: VoteChoice) async throws -> VoteResult {
#if DEBUG
        if currentUserId == nil {
            return try await feedRepository.voteGuestFeed(feedId: feedId, choice: choice)
        }
#endif
        return try await feedRepository.voteFeed(feedId: feedId, choice: choice)
    }

    private func applyVoteResult(_ result: VoteResult, selectedOptionId: Int) {
        let feedId = String(result.feedId)

        func update(_ item: VoteFeedData) -> VoteFeedData {
            let adjustedCounts = result.optimisticCounts(
                hadExistingVote: item.selectedVoteId != nil
            )
            let selectedProfileImageURL = result.myProfileImage.isEmpty
                ? item.userProfileImageURL
                : result.myProfileImage
            let updatedOptions: [VoteGroup.VoteOption] = [
                .init(
                    id: 0,
                    text: "사! 가즈아!",
                    voteCount: adjustedCounts.yes,
                    imageURL: selectedOptionId == 0 ? selectedProfileImageURL : nil
                ),
                .init(
                    id: 1,
                    text: "애매하긴 해..",
                    voteCount: adjustedCounts.no,
                    imageURL: selectedOptionId == 1 ? selectedProfileImageURL : nil
                )
            ]
            return VoteFeedData(
                id: item.id,
                userId: item.userId,
                userName: item.userName,
                userProfileImageURL: item.userProfileImageURL,
                category: item.category,
                timeAgo: item.timeAgo,
                title: item.title,
                content: item.content,
                productImageURLs: item.productImageURLs,
                firstImageSize: item.firstImageSize,
                price: item.price,
                link: item.link,
                voteOptions: updatedOptions,
                selectedVoteId: selectedOptionId,
                isPeriodDone: item.isPeriodDone,
                isMine: item.isMine,
                isVotingLocked: item.isVotingLocked,
                canShowMenu: item.canShowMenu
            )
        }

        if let index = feeds.firstIndex(where: { $0.id == feedId }) {
            feeds[index] = update(feeds[index])
        }
        if let index = myFeeds.firstIndex(where: { $0.id == feedId }) {
            myFeeds[index] = update(myFeeds[index])
        }
    }

    private func toVoteFeedData(_ vote: Vote, isMine: Bool = false) -> VoteFeedData {
        let selectedVoteId: Int? = {
            switch vote.myVoteChoice {
            case .yes: return 0
            case .no: return 1
            case .none: return nil
            }
        }()
        let isMyFeed = isMine || (currentUserId != nil && vote.author.id == currentUserId)

        return VoteFeedData(
            id: String(vote.feedId),
            userId: vote.author.id,
            userName: vote.author.nickname,
            userProfileImageURL: vote.author.profileImage,
            category: vote.category.displayName,
            timeAgo: timeAgoText(from: vote.createdAt),
            title: vote.title,
            content: vote.content,
            productImageURLs: vote.images.map(\.imageUrl),
            firstImageSize: vote.images.first.map { CGSize(width: $0.imageWidth, height: $0.imageHeight) },
            price: formatPrice(vote.price),
            link: vote.link,
            voteOptions: voteOptions(
                yesCount: vote.yesCount,
                noCount: vote.noCount,
                selectedOptionId: selectedVoteId,
                userProfileImageURL: vote.author.profileImage
            ),
            selectedVoteId: selectedVoteId,
            isPeriodDone: vote.voteStatus == .closed,
            isMine: isMyFeed,
            isVotingLocked: isMyFeed,
            canShowMenu: isAuthenticated
        )
    }

    private func voteOptions(
        yesCount: Int,
        noCount: Int,
        selectedOptionId: Int?,
        userProfileImageURL: String
    ) -> [VoteGroup.VoteOption] {
        [
            .init(
                id: 0,
                text: "사! 가즈아!",
                voteCount: yesCount,
                imageURL: selectedOptionId == 0 ? userProfileImageURL : nil
            ),
            .init(
                id: 1,
                text: "애매하긴 해..",
                voteCount: noCount,
                imageURL: selectedOptionId == 1 ? userProfileImageURL : nil
            )
        ]
    }
    
    private func formatPrice(_ price: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        let formatted = formatter.string(from: NSNumber(value: price)) ?? "\(price)"
        return "₩ \(formatted)"
    }

    private func timeAgoText(from components: DateComponents) -> String {
        let calendar = Calendar.current
        guard let date = calendar.date(from: components) else {
            return ""
        }
        let now = Date()
        let diff = calendar.dateComponents([.minute, .hour, .day], from: date, to: now)

        if let day = diff.day, day >= 1 {
            return "\(day)일 전"
        } else if let hour = diff.hour, hour >= 1 {
            return "\(hour)시간 전"
        } else if let minute = diff.minute, minute >= 1 {
            return "\(minute)분 전"
        } else {
            return "방금 전"
        }
    }
}

public extension HomeViewModel {
    struct Argument {
        let navigator: VoteNavigator
        
        public init(navigator: VoteNavigator) {
            self.navigator = navigator
        }
    }
}
