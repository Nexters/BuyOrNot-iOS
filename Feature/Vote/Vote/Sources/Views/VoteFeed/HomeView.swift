//
//  MainView.swift
//  DesignSystem
//
//  Created by 이조은 on 2/6/26.
//

import SwiftUI
import UIKit
import Combine
import Domain
import DesignSystem
import Core

public struct HomeView: View {
    private enum ScrollAnimation {
        static let sensitivity: CGFloat = 50
        static let navigationBarTravelDistance: CGFloat = 72
        static let categoryFilterTravelDistance: CGFloat = 64
    }

    private struct ScrollSample {
        let translation: CGFloat
        let time: Date
    }

    private struct ImageViewerDestination: Hashable, Identifiable {
        let imageURLs: [String]
        let initialIndex: Int
        var id: String { "\(imageURLs.joined(separator: "|"))-\(initialIndex)" }
    }

    @StateObject var viewModel: HomeViewModel

    @State private var selectedTab: FeedTab = .voteFeed
    @State private var showBanner = true
    @State private var showNavigationBar: Bool = true
    @State private var showCategoryFilter: Bool = true
    @State private var showFilterSheet = false
    @State private var enterTime = Date()
    @State private var visibleIndices: Set<Int> = []
    @State private var currentTopVisibleIndex: Int = 0
    @State private var currentLastVisibleIndex: Int = 0
    @State private var isFeedSessionActive = false
    @State private var imageViewerDestination: ImageViewerDestination?
    @State private var lastScrollSample: ScrollSample?
    @State private var gestureStartSample: ScrollSample?

    public init(viewModel: HomeViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    private var shouldHideFilter: Bool {
        switch selectedTab {
        case .voteFeed:
            return viewModel.voteFeedState == .error
        case .myVotes:
            return viewModel.myVoteState == .error
        }
    }

    private var isShowingCategoryEmpty: Bool {
        switch selectedTab {
        case .voteFeed:
            return viewModel.voteFeedState == .success && viewModel.feeds.isEmpty
        case .myVotes:
            return viewModel.myVoteState == .empty
        }
    }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                if showNavigationBar {
                    NavigationBar(
                        isGuest: !viewModel.isAuthenticated,
                        notificationCount: viewModel.notificationCount,
                        onNotificationTap: viewModel.didTapNotification,
                        onProfileTap: viewModel.didTapProfile,
                        onLoginTap: viewModel.didTapLogin
                    )
                    .background(Color.white)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
                }

                FeedSegmentedControl(
                    selectedTab: $selectedTab,
                    tabs: viewModel.isAuthenticated ? FeedTab.allCases : [.voteFeed]
                )
                .background(Color.white)
                .zIndex(2)

                if !shouldHideFilter && showCategoryFilter {
                    FeedCategoryFilterBar(
                        selectedCategories: $viewModel.selectedCategories,
                        showFilterSheet: $showFilterSheet
                    )
                    .padding(.vertical, 10)
                    .background(Color.white)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
                }

                ScrollView {
                    VStack(spacing: 0) {
                        switch selectedTab {
                        case .voteFeed:
                            voteFeedContent
                        case .myVotes:
                            myVotesContent
                        }
                    }
                }
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            handleScrollChanged(with: value)
                        }
                        .onEnded { _ in
                            lastScrollSample = nil
                            gestureStartSample = nil
                        }
                )
            }

            if !isShowingCategoryEmpty {
                FloatingButton(
                    state: .close,
                    onVoteCreate: viewModel.didTapCreateVote
                )
            }

            if showFilterSheet {
                FeedFilterSheet(
                    selectedFilter: $viewModel.selectedFilter,
                    isPresented: $showFilterSheet
                )
                .transition(.opacity)
                .zIndex(10)
            }

            VStack {
                Spacer()
                BNSnackBar(
                    item: viewModel.snackBar.currentItem,
                    state: $viewModel.snackBar.barState
                )
                .padding(.bottom, 90)
            }
        }
        .task {
            await viewModel.fetchFeeds()
        }
        .onAppear {
            startFeedSessionIfNeeded()
            refreshNotificationCount()
        }
        .onDisappear {
            stopFeedSessionIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            startFeedSessionIfNeeded()
            refreshNotificationCount()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            stopFeedSessionIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: .voteFeedDidCreate)) { _ in
            let shouldRefreshMyFeedsDirectly = selectedTab == .myVotes
            focusMyVotesTab()
            Task {
                await viewModel.fetchFeeds()
                if shouldRefreshMyFeedsDirectly {
                    await viewModel.fetchMyFeeds()
                }
            }
        }
        .onChange(of: viewModel.selectedFilter) { _, _ in
            switch selectedTab {
            case .voteFeed:
                Task { await viewModel.fetchFeeds() }
            case .myVotes:
                Task { await viewModel.fetchMyFeeds() }
            }
        }
        .onChange(of: selectedTab) { _, newValue in
            if newValue == .myVotes {
                Task { await viewModel.fetchMyFeeds() }
            }
        }
        .onChange(of: viewModel.selectedCategories) { _, _ in
            switch selectedTab {
            case .voteFeed:
                Task { await viewModel.fetchFeeds() }
            case .myVotes:
                Task { await viewModel.fetchMyFeeds() }
            }
        }
        .navigationDestination(item: $imageViewerDestination) { destination in
            FullScreenImageView(
                imageURLs: destination.imageURLs,
                initialIndex: destination.initialIndex
            )
        }
    }

    private func refreshNotificationCount() {
        Task {
            await viewModel.refreshNotifications()
        }
    }

    private var voteFeedTooltipId: String? {
        viewModel.feeds.first(where: { $0.link != nil && !($0.link!.isEmpty) })?.id
    }

    // 스크롤 방향과 이동량을 기준으로 상단 바 노출 상태를 갱신합니다.
    private func handleScrollChanged(with value: DragGesture.Value) {
        let currentSample = ScrollSample(
            translation: value.translation.height,
            time: value.time
        )
        if gestureStartSample == nil {
            gestureStartSample = currentSample
        }

        defer { lastScrollSample = currentSample }

        let verticalTranslation = currentSample.translation
        let verticalScrollValue = abs(verticalTranslation)
        guard verticalScrollValue >= ScrollAnimation.sensitivity else { return }

        let shouldShowBars = verticalTranslation > 0
        guard showNavigationBar != shouldShowBars || showCategoryFilter != shouldShowBars else {
            return
        }

        let duration = scrollAnimationDuration(for: currentSample)

        withAnimation(.easeInOut(duration: duration)) {
            showNavigationBar = shouldShowBars
            showCategoryFilter = shouldShowBars
        }
    }

    // 스크롤 속도를 기반으로 상단 바 애니메이션 시간을 계산합니다.
    private func scrollAnimationDuration(for currentSample: ScrollSample) -> Double {
        let chromeTravelDistance = ScrollAnimation.navigationBarTravelDistance
            + (shouldHideFilter ? 0 : ScrollAnimation.categoryFilterTravelDistance)

        if let lastScrollSample {
            let deltaTranslation = abs(currentSample.translation - lastScrollSample.translation)
            let deltaTime = currentSample.time.timeIntervalSince(lastScrollSample.time)

            if deltaTranslation > 0, deltaTime > 0 {
                let pointsPerSecond = deltaTranslation / deltaTime
                return chromeTravelDistance / pointsPerSecond
            }
        }

        if let gestureStartSample {
            let totalTranslation = abs(currentSample.translation - gestureStartSample.translation)
            let totalTime = currentSample.time.timeIntervalSince(gestureStartSample.time)

            if totalTranslation > 0, totalTime > 0 {
                let pointsPerSecond = totalTranslation / totalTime
                return chromeTravelDistance / pointsPerSecond
            }
        }

        return 0.25
    }

    private var myFeedTooltipId: String? {
        viewModel.myFeeds.first(where: { $0.link != nil && !($0.link!.isEmpty) })?.id
    }

    @ViewBuilder
    private var voteFeedContent: some View {
        switch viewModel.voteFeedState {
        case .loading:
            ProgressView().padding(.top, 100)

        case .success:
            if viewModel.feeds.isEmpty {
                CategoryEmptyView {
                    viewModel.didTapCreateVote()
                }
                .padding(.top, 90)
            } else {
                if showBanner {
                    VStack {
                        Banner(
                            image: .feed_banner,
                            text: "고민되는 소비가 있나요?",
                            onClose: {
                                withAnimation { showBanner = false }
                            },
                            onAction: {
                                viewModel.didTapCreateVote()
                            }
                        )
                        .padding(.top, 6)
                        .padding(.bottom, 12)
                        BNDivider(size: .s)
                    }
                    .padding(.horizontal, 20)
                }

                LazyVStack(spacing: 0) {
                    ForEach(Array(viewModel.feeds.enumerated()), id: \.element.id) { index, feed in
                        VoteFeed(
                            data: feed,
                            showLinkTooltip: feed.id == voteFeedTooltipId,
                            showBottomDivider: index < viewModel.feeds.count - 1,
                            onDelete: { Task { await viewModel.deleteFeed(feedId: feed.id) } },
                            onReport: { Task { await viewModel.reportFeed(feedId: feed.id) } },
                            onBlock: { Task { await viewModel.blockUser(userId: feed.userId, userName: feed.userName) } },
                            onVote: { optionId in
                                Task { await viewModel.vote(feedId: feed.id, optionId: optionId) }
                            },
                            onOpenImageViewer: { imageURLs, initialIndex in
                                imageViewerDestination = ImageViewerDestination(
                                    imageURLs: imageURLs,
                                    initialIndex: initialIndex
                                )
                            }
                        )
                        .onAppear {
                            visibleIndices.insert(index)
                            updateVisibleIndices()
                            Task { await viewModel.fetchMoreIfNeeded(currentFeedId: feed.id) }
                        }
                        .onDisappear {
                            visibleIndices.remove(index)
                            updateVisibleIndices()
                        }
                    }
                }

                if viewModel.isLoadingMore {
                    ProgressView()
                        .padding(.vertical, 20)
                }
            }

        case .error:
            FeedErrorView {
                Task { await viewModel.fetchFeeds() }
            }
            .padding(.top, 140)
        }
    }

    @ViewBuilder
    private var myVotesContent: some View {
        switch viewModel.myVoteState {
        case .loading:
            ProgressView()
                .padding(.top, 100)

        case .success:
            LazyVStack(spacing: 0) {
                ForEach(Array(viewModel.myFeeds.enumerated()), id: \.element.id) { index, feed in
                    VoteFeed(
                        data: feed,
                        showLinkTooltip: feed.id == myFeedTooltipId,
                        showBottomDivider: index < viewModel.myFeeds.count - 1,
                        onDelete: { Task { await viewModel.deleteFeed(feedId: feed.id) } },
                        onReport: { Task { await viewModel.reportFeed(feedId: feed.id) } },
                        onBlock: { Task { await viewModel.blockUser(userId: feed.userId, userName: feed.userName) } },
                        onVote: { optionId in
                            Task { await viewModel.vote(feedId: feed.id, optionId: optionId) }
                        },
                        onOpenImageViewer: { imageURLs, initialIndex in
                            imageViewerDestination = ImageViewerDestination(
                                imageURLs: imageURLs,
                                initialIndex: initialIndex
                            )
                        }
                    )
                    .onAppear {
                        visibleIndices.insert(index)
                        updateVisibleIndices()
                    }
                    .onDisappear {
                        visibleIndices.remove(index)
                        updateVisibleIndices()
                    }
                }
            }

        case .empty:
            CategoryEmptyView {
                viewModel.didTapCreateVote()
            }
            .padding(.top, 90)

        case .error:
            FeedErrorView {
                Task { await viewModel.fetchMyFeeds() }
            }
            .padding(.top, 140)
        }
    }

    // 현재 화면에 보이는 피드 인덱스의 시작과 끝 값을 갱신합니다.
    private func updateVisibleIndices() {
        guard visibleIndices.isEmpty == false else { return }
        currentTopVisibleIndex = visibleIndices.min() ?? currentTopVisibleIndex
        currentLastVisibleIndex = visibleIndices.max() ?? currentLastVisibleIndex
    }

    private func focusMyVotesTab() {
        withAnimation {
            selectedTab = .myVotes
            showNavigationBar = true
            showCategoryFilter = true
        }
    }

    // 피드 체류 세션이 비활성 상태일 때만 조회 추적을 시작합니다.
    private func startFeedSessionIfNeeded() {
        guard isFeedSessionActive == false else { return }
        isFeedSessionActive = true
        enterTime = Date()
        viewModel.trackFeedViewed(firstVisibleItemIndex: currentTopVisibleIndex)
    }

    // 진행 중인 피드 체류 세션을 종료하고 이탈 이벤트를 기록합니다.
    private func stopFeedSessionIfNeeded() {
        guard isFeedSessionActive else { return }
        isFeedSessionActive = false
        let elapsed = Float(Date().timeIntervalSince(enterTime))
        viewModel.trackFeedExited(
            timeSpentSeconds: elapsed,
            lastVisibleItemIndex: currentLastVisibleIndex
        )
    }
}

enum FeedTab: String, CaseIterable {
    case voteFeed = "투표 피드"
    case myVotes = "내 투표"
}

enum FeedFilter: String, CaseIterable {
    case all = "전체"
    case ongoing = "진행중 투표"
    case closed = "마감된 투표"
}



struct FeedSegmentedControl: View {
    @Binding var selectedTab: FeedTab
    let tabs: [FeedTab]
    @Namespace private var namespace

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                ForEach(tabs, id: \.self) { tab in
                    TabItem(
                        title: tab.rawValue,
                        isSelected: selectedTab == tab,
                        namespace: namespace,
                        onTap: {
                            selectedTab = tab
                        }
                    )
                    .fixedSize()
                }
                Spacer()
            }
            .padding(.horizontal, 20)

            Rectangle()
                .fill(ColorPalette.gray100)
                .frame(height: 2)
        }
        .padding(.top, 12)
    }
}

private struct TabItem: View {
    let title: String
    let isSelected: Bool
    let namespace: Namespace.ID
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: 9) {
            BNText(title)
                .style(
                    style: isSelected ? .t3b : .b4m,
                    color: ColorPalette.gray1000
                )

            if isSelected {
                Rectangle()
                    .fill(ColorPalette.gray1000)
                    .frame(height: 3)
                    .padding(.horizontal, -4)
                    .matchedGeometryEffect(id: "indicator", in: namespace)
            } else {
                Rectangle()
                    .fill(Color.clear)
                    .frame(height: 3)
            }
        }
        .onTapGesture(perform: onTap)
    }
}

struct FeedCategoryFilterBar: View {
    @Binding var selectedCategories: Set<FeedCategory>
    @Binding var showFilterSheet: Bool

    private let allChipId = "전체"

    var body: some View {
        ZStack(alignment: .leading) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        Color.clear.frame(width: 50)
                        BNChip(
                            title: "전체",
                            state: selectedCategories.isEmpty ? .selected : .unselected,
                            onTap: {
                                selectedCategories = []
                                proxy.scrollTo(allChipId, anchor: .center)
                            }
                        )
                        .id(allChipId)
                        ForEach(FeedCategory.allCases, id: \.rawValue) { category in
                            BNChip(
                                title: category.displayName,
                                state: selectedCategories.contains(category) ? .selected : .unselected,
                                onTap: {
                                    if selectedCategories.contains(category) {
                                        selectedCategories.remove(category)
                                    } else {
                                        selectedCategories.insert(category)
                                        if selectedCategories.count == FeedCategory.allCases.count {
                                            selectedCategories = []
                                            proxy.scrollTo(allChipId, anchor: .center)
                                        } else {
                                            proxy.scrollTo(category.rawValue, anchor: .center)
                                        }
                                    }
                                }
                            )
                            .id(category.rawValue)
                        }
                    }
                    .padding(.trailing, 20)
                }
                .padding(.leading, 20)
                .frame(height: 36)
            }

            HStack(spacing: 0) {
                Color.white
                    .frame(width: 28, height: 36)
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(0.0001), location: 0.1848),
                        .init(color: Color.white.opacity(0.74), location: 0.346),
                        .init(color: .white, location: 0.5),
                        .init(color: .white, location: 1.0)
                    ],
                    startPoint: .trailing,
                    endPoint: .leading
                )
                .frame(width: 36, height: 36)
            }
            .padding(.leading, 20)

            FeedFilterIconChip(onTap: { showFilterSheet = true })
                .padding(.leading, 20)
        }
    }
}

private struct FeedFilterSheet: View {
    @Binding var selectedFilter: FeedFilter
    @Binding var isPresented: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) { isPresented = false }
                }

            VStack(spacing: 0) {
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(ColorPalette.gray400)
                        .frame(width: 40, height: 4)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 10)

                    BNText("피드 정렬")
                        .style(style: .s1sb, color: ColorPalette.gray950)
                        .padding(.leading, 24)
                        .padding(.top, 30)
                }
                .frame(height: 62)

                VStack(spacing: 18) {
                    ForEach(FeedFilter.allCases, id: \.self) { filter in
                        FilterOptionRow(
                            title: filter.rawValue,
                            isSelected: selectedFilter == filter,
                            onTap: {
                                selectedFilter = filter
                                withAnimation(.easeInOut(duration: 0.2)) { isPresented = false }
                            }
                        )
                    }
                    Color.clear.frame(height: 30)
                }
                .padding(.horizontal, 24)
                .padding(.top, 10)
            }
            .frame(maxWidth: .infinity)
            .background(ColorPalette.gray0)
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .padding(.horizontal, 14)
            .padding(.bottom, 50)
        }
        .ignoresSafeArea()
    }
}

private struct FilterOptionRow: View {
    let title: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button {
            onTap()
        } label: {
            HStack {
                BNText(title)
                    .style(
                        style: isSelected ? .s3sb : .b3m,
                        color: isSelected ? ColorPalette.gray950 : ColorPalette.gray700
                    )
                Spacer()
                if isSelected {
                    BNImage(.check)
                        .style(color: ColorPalette.gray950, size: 20)
                }
            }
            .frame(height: 30)
        }
        .buttonStyle(.plain)
    }
}

private struct FeedFilterIconChip: View {
    let onTap: () -> Void

    var body: some View {
        Button { onTap() } label: {
            BNImage(.list)
                .style(color: ColorPalette.gray950, size: 20)
                .frame(width: 44, height: 36)
                .background(ColorPalette.gray0)
                .clipShape(Capsule())
                .overlay {
                    Capsule()
                        .stroke(ColorPalette.gray300, lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
    }
}

private struct PreviewFeedRepository: FeedRepository {
    func getVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> Domain.VotePage {
        VotePage(votes: [], nextCursor: nil, hasNext: false)
    }
    func getMyVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> Domain.VotePage {
        VotePage(votes: [], nextCursor: nil, hasNext: false)
    }
    func postVoteFeed(info: Domain.VoteCreateInfo) async throws -> Int { 0 }
    func voteFeed(feedId: Int, choice: Domain.VoteChoice) async throws -> Domain.VoteResult {
        VoteResult(feedId: feedId, choice: choice, yesCount: 0, noCount: 0, totalCount: 0)
    }
    func voteGuestFeed(feedId: Int, choice: Domain.VoteChoice) async throws -> Domain.VoteResult {
        VoteResult(feedId: feedId, choice: choice, yesCount: 0, noCount: 0, totalCount: 0)
    }
    func reportVoteFeed(feedId: Int) async throws {}
    func deleteVoteFeed(feedId: Int) async throws {}
    func getFeedDetail(feedId: Int) async throws -> Vote {
        Vote(
            feedId: feedId,
            content: "",
            price: 0,
            category: .etc,
            yesCount: 0,
            noCount: 0,
            voteStatus: .open,
            images: [],
            author: FeedAuthor(id: 0, nickname: "", profileImage: ""),
            createdAt: DateComponents(),
            hasVoted: false,
            myVoteChoice: nil,
            link: nil,
            title: nil
        )
    }
}

private struct PreviewUserRepository: UserRepository {
    func cacheUser(_ user: User) {}
    func clearCachedUser() {}

    func getMe() async throws -> User {
        User(id: 1, nickname: "preview", profileImage: "", socialAccount: "KAKAO", email: "")
    }
    func getCachedUser() -> User? {
        User(id: 1, nickname: "preview", profileImage: "", socialAccount: "KAKAO", email: "")
    }
    func postAppOpen() async throws {}
    func updateFCMToken(_ token: String) async throws {}
    func deleteAccount() async throws {}
    func blockUser(userId: Int) async throws {}
    func getBlockedUsers() async throws -> [BlockedUser] { [] }
    func unblockUser(userId: Int) async throws {}
}

private struct PreviewReportFeedRepository: ReportFeedRepository {
    func saveReportFeed(_ feed: ReportFeed) {}
    func getReportFeed() -> ReportFeed? { nil }
    func removeReportFeed() {}
}

private struct PreviewNotificationRepository: NotificationRepository {
    func getNotifications(type: String?) async throws -> [AppNotification] { [] }
    func patchNotificationRead(id: String) async throws {}
    func getNotificationUnreadCount() async throws -> Int { 3 }
}

private struct MockVoteNavigator: VoteNavigator {
    func navigateToHome() {}
    func navigateToNotification() {}
    func navigateToMyPage() {}
    func navigateToLogin() {}
    func presentCreateVote() {}
    func navigateToFeedDetail(feedId: Int) {}
}

#Preview {
    let _ = BNFont.loadFonts()
    HomeView(
        viewModel: HomeViewModel(
            feedRepository: PreviewFeedRepository(),
            notificationStore: PreviewNotificationStore(),
            userRepository: PreviewUserRepository(),
            reportFeedRepository: PreviewReportFeedRepository(),
            analytics: DebugAnalyticsTracker(),
            argument: .init(
                navigator: MockVoteNavigator()
            )
        )
    )
}

private final class PreviewNotificationStore: NotificationStoreType {
    var notifications: [AppNotification] = [
        AppNotification(
            notificationId: 1,
            feedId: 1,
            feedTitle: "미리보기 알림 1",
            type: .myFeedClosed,
            title: "",
            body: "",
            isRead: false,
            voteClosedAt: DateComponents(year: 2026, month: 8, day: 30),
            resultPercent: 0,
            resultLabel: .yes,
            viewUrl: nil
        ),
        AppNotification(
            notificationId: 2,
            feedId: 2,
            feedTitle: "미리보기 알림 2",
            type: .participatedFeedClosed,
            title: "",
            body: "",
            isRead: false,
            voteClosedAt: DateComponents(year: 2026, month: 8, day: 30),
            resultPercent: 0,
            resultLabel: .yes,
            viewUrl: nil
        ),
        AppNotification(
            notificationId: 3,
            feedId: 3,
            feedTitle: "미리보기 알림 3",
            type: .myFeedClosed,
            title: "",
            body: "",
            isRead: false,
            voteClosedAt: DateComponents(year: 2026, month: 8, day: 30),
            resultPercent: 0,
            resultLabel: .yes,
            viewUrl: nil
        ),
    ]
    var state: NotificationStoreState = .loaded
    var unreadCount: Int { notifications.filter { $0.isRead == false }.count }
    var unreadCountPublisher: AnyPublisher<Int, Never> { Just(unreadCount).eraseToAnyPublisher() }
    var notificationsPublisher: AnyPublisher<[AppNotification], Never> { Just(notifications).eraseToAnyPublisher() }
    var statePublisher: AnyPublisher<NotificationStoreState, Never> { Just(state).eraseToAnyPublisher() }

    func refresh(force: Bool) async {}
    func markAsRead(id: String) async {}
    func remove(id: String) async {}
    func clear() async {}
}
