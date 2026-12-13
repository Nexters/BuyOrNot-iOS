//
//  VoteMigrationTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/06.
//

import Auth
import Combine
import Core
import DesignSystem
import Domain
import SharedStore
import UIKit
import XCTest
@testable import Vote

@MainActor
final class VoteMigrationTests: XCTestCase {
    private func home(_ repository: VoteTestRepository, store: VoteTestNotificationStore = VoteTestNotificationStore()) -> HomeReactor {
        HomeReactor(feedRepository: repository, notificationStore: store, userRepository: repository, reportFeedRepository: repository, analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
    }
    private func composer(_ repository: VoteTestRepository, delegate: CreateVoteDelegate? = nil) -> CreateVoteReactor {
        CreateVoteReactor(uploadsRepository: repository, feedRepository: repository, pendingVoteCreateInfoRepository: repository, userRepository: repository, analytics: repository, argument: .init(delegate: delegate))
    }
    private func settle() async { try? await Task.sleep(for: .milliseconds(80)) }
    private func imageData(width: Int = 120, height: Int = 80) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).pngData { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
            UIColor.green.setFill(); context.fill(CGRect(x: width / 2, y: 0, width: width / 2, height: height))
        }
    }
    private func result() -> VoteImageEditResult {
        let data = imageData()
        return VoteImageEditResult(image: UIImage(data: data)!, data: data, transform: VoteImageTransform())
    }

    func testUIKitNavigationGestureOnlyBeginsAfterPush() throws {
        let navigation = BNNavigationController(rootViewController: UIViewController())
        navigation.loadViewIfNeeded()
        let gesture = try XCTUnwrap(navigation.interactivePopGestureRecognizer)
        XCTAssertTrue(gesture.delegate === navigation)
        XCTAssertFalse(navigation.gestureRecognizerShouldBegin(gesture))

        navigation.pushViewController(UIViewController(), animated: false)

        XCTAssertTrue(navigation.gestureRecognizerShouldBegin(gesture))
    }

    func testNavigationBarTapReachesReactorAndClosesScreen() async throws {
        let repository = VoteTestRepository()
        let detailReactor = FeedDetailReactor(feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42))
        let notificationReactor = NotificationReactor(notificationStore: VoteTestNotificationStore(), argument: .init(navigator: repository))
        let policyReactor = PolicyReactor()
        let closed = expectation(description: "Navigation screens close")
        closed.expectedFulfillmentCount = 3
        var closeCount = 0
        let onBack = {
            closeCount += 1
            closed.fulfill()
        }
        let controllers: [UIViewController] = [
            FeedDetailViewController(reactor: detailReactor, onBack: onBack),
            NotificationViewController(reactor: notificationReactor, onBack: onBack),
            PolicyViewController(reactor: policyReactor, onBack: onBack)
        ]
        for controller in controllers {
            controller.loadViewIfNeeded()
            let bar = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? BNNavigationBar }.first)
            XCTAssertTrue(bar.delegate === controller)
            let button = try XCTUnwrap(bar.subviews.compactMap { $0 as? UIButton }.first)
            button.sendActions(for: .touchUpInside)
        }
        await fulfillment(of: [closed], timeout: 2)
        XCTAssertEqual(detailReactor.currentState.dismissEventID, 1)
        XCTAssertEqual(notificationReactor.currentState.dismissEventID, 1)
        XCTAssertEqual(policyReactor.currentState.dismissEventId, 1)

        detailReactor.send(.didCopyShareLink)
        notificationReactor.send(.storeChanged([], .loaded))
        policyReactor.send(.didDismissWebView)
        await settle()
        XCTAssertEqual(closeCount, 3, "Subsequent state updates must not repeat navigation")
    }

    func testHomeFetchMapsDomainFeed() async {
        let repository = VoteTestRepository()
        repository.votes = [.sampleVote()]
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await settle()
        XCTAssertEqual(reactor.currentState.feedPhase, .success)
        XCTAssertEqual(reactor.currentState.feeds.first?.title, "이 상품 살까요?")
        XCTAssertEqual(reactor.currentState.feeds.first?.price, "₩ 31,900")
        XCTAssertEqual(reactor.currentState.feeds.first?.isVotingLocked, false)
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [10, 5])
    }

    func testProductCarouselSnapsToImageAndClampsAtEdges() {
        let feed = VoteFeedView()
        let scroll = UIScrollView(frame: CGRect(x: 0, y: 0, width: 393, height: 300))
        scroll.contentSize = CGSize(width: 1119, height: 300)
        var target = CGPoint(x: 240, y: 0)
        feed.scrollViewWillEndDragging(scroll, withVelocity: .zero, targetContentOffset: &target)
        XCTAssertEqual(target.x, 319)
        target.x = -100
        feed.scrollViewWillEndDragging(scroll, withVelocity: .zero, targetContentOffset: &target)
        XCTAssertEqual(target.x, 0)
        target.x = 1200
        feed.scrollViewWillEndDragging(scroll, withVelocity: .zero, targetContentOffset: &target)
        XCTAssertEqual(target.x, 726)
    }
    func testHomeFilterAndCategoriesReachRepository() async {
        let repository = VoteTestRepository()
        let reactor = home(repository)
        reactor.send(.selectFilter(.closed)); await settle()
        reactor.send(.selectCategories([.etc])); await settle()
        XCTAssertEqual(repository.requests.last?.status, "CLOSED")
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.etc.rawValue)
    }

    func testChiikawaUsesFixedCategoryForInitialRetryAndNextPageAndRestoresFeedFilters() async {
        let repository = VoteTestRepository()
        repository.feedLoader = { _, cursor, _, _ in
            VotePage(votes: [VoteTestRepository.sampleVote(id: cursor == nil ? 42 : 43)], nextCursor: cursor == nil ? 42 : nil, hasNext: cursor == nil)
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad); await settle()
        reactor.send(.selectFilter(.closed)); await settle()
        reactor.send(.selectCategories([.food])); await settle()
        reactor.send(.selectTab(.category(.chiikawa))); await settle()
        XCTAssertEqual(reactor.currentState.selectedTab, .category(.chiikawa))
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.chiikawa.rawValue)
        XCTAssertNil(repository.requests.last?.status)
        XCTAssertNil(repository.requests.last?.cursor)
        XCTAssertTrue(repository.hotRequests.isEmpty)

        reactor.send(.loadMore("42")); await settle()
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.chiikawa.rawValue)
        XCTAssertNil(repository.requests.last?.status)
        XCTAssertEqual(repository.requests.last?.cursor, 42)
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["42", "43"])

        reactor.send(.retry); await settle()
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.chiikawa.rawValue)
        XCTAssertNil(repository.requests.last?.status)
        XCTAssertNil(repository.requests.last?.cursor)

        reactor.send(.selectTab(.voteFeed)); await settle()
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.food.rawValue)
        XCTAssertEqual(repository.requests.last?.status, HomeFilter.closed.status)
    }

    func testChiikawaIgnoresHiddenFilterActionsAndBackfillsWithFixedCategory() async {
        let repository = VoteTestRepository()
        repository.feedLoader = { _, cursor, _, _ in
            VotePage(votes: [VoteTestRepository.sampleVote(id: cursor == nil ? 42 : 43)], nextCursor: cursor == nil ? 42 : nil, hasNext: cursor == nil)
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad); await settle()
        reactor.send(.selectTab(.category(.chiikawa))); await settle()
        let requestCount = repository.requests.count
        reactor.send(.selectCategories([.food]))
        reactor.send(.selectFilter(.closed)); await settle()
        XCTAssertEqual(repository.requests.count, requestCount)
        XCTAssertTrue(reactor.currentState.selectedCategories.isEmpty)
        XCTAssertEqual(reactor.currentState.selectedFilter, .all)

        reactor.send(.deleteFeed("42")); await settle()
        XCTAssertEqual(repository.requests.last?.category, FeedCategory.chiikawa.rawValue)
        XCTAssertNil(repository.requests.last?.status)
        XCTAssertEqual(repository.requests.last?.cursor, 42)
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["43"])
    }

    func testHotRetainsCategoryFilteringAndIgnoresStatusFilterActions() async {
        let repository = VoteTestRepository()
        let reactor = home(repository)
        reactor.send(.selectTab(.hot)); await settle()
        reactor.send(.selectCategories([.food])); await settle()
        XCTAssertEqual(repository.hotRequests.last?.category, FeedCategory.food.rawValue)
        let requestCount = repository.hotRequests.count
        reactor.send(.selectFilter(.closed)); await settle()
        XCTAssertEqual(repository.hotRequests.count, requestCount)
        XCTAssertEqual(reactor.currentState.selectedFilter, .all)
        XCTAssertTrue(repository.requests.isEmpty)
    }

    func testLeavingChiikawaIgnoresItsLateResponse() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote(id: 100)]
        let started = expectation(description: "Chiikawa request starts")
        var pending: CheckedContinuation<VotePage, Error>?
        let reactor = home(repository)
        reactor.send(.viewDidLoad); await settle()
        repository.feedLoader = { _, _, _, _ in
            try await withCheckedThrowingContinuation { continuation in
                pending = continuation
                started.fulfill()
            }
        }
        reactor.send(.selectTab(.category(.chiikawa)))
        await fulfillment(of: [started], timeout: 2)
        reactor.send(.selectTab(.hot)); await settle()
        pending?.resume(returning: VotePage(votes: [VoteTestRepository.sampleVote()], nextCursor: 42, hasNext: true))
        await settle()
        XCTAssertEqual(reactor.currentState.selectedTab, .hot)
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["100"])
        XCTAssertFalse(reactor.currentState.isLoadingMore)
    }

    func testHomeCategoryChangeCancelsPreviousRequestAndIgnoresLateSuccess() async {
        await assertLatestCategoryWins(tab: .voteFeed, previousRequestFails: false)
    }

    func testMyVotesCategoryChangeCancelsPreviousRequestAndIgnoresLateSuccess() async {
        await assertLatestCategoryWins(tab: .myVotes, previousRequestFails: false)
    }

    func testMyVotesCategoryChangeIgnoresLateFailure() async {
        await assertLatestCategoryWins(tab: .myVotes, previousRequestFails: true)
    }

    private func assertLatestCategoryWins(tab: HomeTab, previousRequestFails: Bool) async {
        let repository = VoteTestRepository()
        let started = expectation(description: "Both category requests start")
        started.expectedFulfillmentCount = 2
        let cancelled = expectation(description: "Previous request is cancelled")
        var pending: [CheckedContinuation<VotePage, Error>] = []
        repository.feedLoader = { _, _, _, _ in
            let isPrevious = pending.isEmpty
            return try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    pending.append(continuation)
                    started.fulfill()
                }
            } onCancel: {
                if isPrevious { cancelled.fulfill() }
            }
        }
        let reactor = home(repository)
        reactor.send(tab == .voteFeed ? .viewDidLoad : .selectTab(.myVotes))
        await settle()
        XCTAssertEqual(pending.count, 1)
        reactor.send(.selectCategories([.etc]))
        await fulfillment(of: [started, cancelled], timeout: 2)
        guard pending.count == 2 else { return }

        pending[1].resume(returning: VotePage(votes: [VoteTestRepository.sampleVote(id: 100)], nextCursor: nil, hasNext: false))
        await settle()
        if previousRequestFails {
            pending[0].resume(throwing: VoteTestRepository.TestError.failed)
        } else {
            pending[0].resume(returning: VotePage(votes: [VoteTestRepository.sampleVote(id: 42)], nextCursor: 42, hasNext: true))
        }
        await settle()

        XCTAssertEqual(reactor.currentState.selectedCategories, [.etc])
        if tab == .voteFeed {
            XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["100"])
            XCTAssertEqual(reactor.currentState.feedPhase, .success)
        } else {
            XCTAssertEqual(reactor.currentState.myFeeds.map(\.id), ["100"])
            XCTAssertEqual(reactor.currentState.myFeedPhase, .success)
        }
    }

    func testCategoryChangeCancelsPaginationWithoutChangingNewCursorOrLoadingState() async {
        let repository = VoteTestRepository()
        let oldPageStarted = expectation(description: "Old pagination starts")
        let newPageStarted = expectation(description: "New pagination starts")
        let cancelled = expectation(description: "Old pagination is cancelled")
        var oldPage: CheckedContinuation<VotePage, Error>?
        var newPage: CheckedContinuation<VotePage, Error>?
        repository.feedLoader = { _, cursor, _, category in
            if cursor == 42 {
                return try await withTaskCancellationHandler {
                    try await withCheckedThrowingContinuation { continuation in
                        oldPage = continuation
                        oldPageStarted.fulfill()
                    }
                } onCancel: { cancelled.fulfill() }
            }
            if cursor == 100 {
                return try await withCheckedThrowingContinuation { continuation in
                    newPage = continuation
                    newPageStarted.fulfill()
                }
            }
            let id = category == nil ? 42 : 100
            return VotePage(votes: [VoteTestRepository.sampleVote(id: id)], nextCursor: id, hasNext: true)
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await settle()
        reactor.send(.loadMore("42"))
        await fulfillment(of: [oldPageStarted], timeout: 2)
        reactor.send(.selectCategories([.etc]))
        await fulfillment(of: [cancelled], timeout: 2)
        await settle()
        XCTAssertFalse(reactor.currentState.isLoadingMore)
        reactor.send(.loadMore("100"))
        await fulfillment(of: [newPageStarted], timeout: 2)

        oldPage?.resume(returning: VotePage(votes: [VoteTestRepository.sampleVote(id: 43)], nextCursor: 43, hasNext: true))
        await settle()
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["100"])
        XCTAssertTrue(reactor.currentState.isLoadingMore)
        XCTAssertEqual(repository.requests.last?.cursor, 100)

        newPage?.resume(returning: VotePage(votes: [VoteTestRepository.sampleVote(id: 101)], nextCursor: nil, hasNext: false))
        await settle()
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["100", "101"])
        XCTAssertFalse(reactor.currentState.isLoadingMore)
    }
    func testMyVotesEmptyAndRetry() async {
        let repository = VoteTestRepository()
        let reactor = home(repository)
        reactor.send(.selectTab(.myVotes)); await settle()
        XCTAssertEqual(reactor.currentState.myFeedPhase, .empty)
        repository.myVotes = [.sampleVote(authorID: 1)]
        reactor.send(.retry); await settle()
        XCTAssertTrue(reactor.currentState.myFeeds.first?.isVotingLocked == true)
    }
    func testHomeReportPersistsAndRemovesFeed() async {
        let repository = VoteTestRepository()
        repository.votes = [.sampleVote()]
        let reactor = home(repository)
        reactor.send(.viewDidLoad); await settle()
        reactor.send(.reportFeed("42")); await settle()
        XCTAssertEqual(repository.reportedIDs, [42])
        XCTAssertEqual(repository.reportFeed?.ids, ["42"])
        XCTAssertTrue(reactor.currentState.feeds.isEmpty)
        XCTAssertNotNil(reactor.currentState.snackBarEvent.item)
    }
    func testPaginationDoesNotAppendDuplicateFeeds() async {
        let repository = VoteTestRepository()
        repository.votes = [.sampleVote()]; repository.hasNext = true; repository.nextCursor = 42
        let reactor = home(repository)
        reactor.send(.viewDidLoad); await settle()
        reactor.send(.loadMore("42")); await settle()
        XCTAssertEqual(reactor.currentState.feeds.count, 1)
        XCTAssertEqual(repository.requests.last?.cursor, 42)
        XCTAssertFalse(reactor.currentState.isLoadingMore)
    }
    func testFeedVoteAndFailureBehavior() async {
        let repository = VoteTestRepository()
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42))
        reactor.send(.viewDidLoad); await settle()
        reactor.send(.vote(0)); await settle()
        XCTAssertEqual(reactor.currentState.feed?.selectedVoteId, 0)
        XCTAssertEqual(repository.submittedChoices.count, 1)
        repository.shouldFail = true
        reactor.send(.deleteFeed); await settle()
        XCTAssertEqual(reactor.currentState.dismissEventID, 1)
    }
    func testNotificationMappingFilterAndReadRouting() async {
        let repository = VoteTestRepository()
        let store = VoteTestNotificationStore()
        let item = AppNotification(notificationId: 1, feedId: 42, feedTitle: "테스트 투표", type: .myFeedClosed, title: "", body: "", isRead: false, voteClosedAt: DateComponents(year: 2026, month: 10, day: 5), resultPercent: 0, resultLabel: .yes, viewUrl: nil)
        store.update([item])
        let reactor = NotificationReactor(notificationStore: store, argument: .init(navigator: repository))
        await settle()
        XCTAssertEqual(reactor.currentState.notifications.first?.status, "투표 종료")
        reactor.send(.didTapNotification(reactor.currentState.notifications[0])); await settle()
        XCTAssertEqual(store.readIDs, ["1"])
        XCTAssertEqual(repository.destinations, ["feed:42"])
        reactor.send(.selectFilter(.participated)); await settle()
        XCTAssertTrue(reactor.currentState.notifications.isEmpty)
        XCTAssertEqual(reactor.currentState.phase, .empty)
    }
    func testNotificationKeepsListOnLoadingAndFailure() async {
        let repository = VoteTestRepository()
        let store = VoteTestNotificationStore()
        let reactor = NotificationReactor(notificationStore: store, argument: .init(navigator: repository))
        store.update([], state: .loading); await settle()
        XCTAssertEqual(reactor.currentState.phase, .loading)
        store.update([], state: .failed); await settle()
        XCTAssertEqual(reactor.currentState.phase, .error)
    }
    func testComposerLimitsAndPriceFormattingMatchLegacy() {
        let repository = VoteTestRepository()
        let reactor = composer(repository)
        reactor.send(.changeTitle(String(repeating: "가", count: 45)))
        reactor.send(.changeContents(String(repeating: "나", count: 105)))
        reactor.send(.changePrice("123456"))
        XCTAssertEqual(reactor.currentState.title.count, 40)
        XCTAssertEqual(reactor.currentState.contents.count, 100)
        XCTAssertEqual(reactor.currentState.price, 123456.toCurrency)
        reactor.send(.changePrice("100000001"))
        XCTAssertEqual(reactor.currentState.price, 123456.toCurrency)
    }
    func testComposerRequiresImageCategoryPriceAndTitle() {
        let reactor = composer(VoteTestRepository())
        reactor.send(.changeTitle("상품")); reactor.send(.changePrice("31900")); reactor.send(.selectCategory(.etc))
        XCTAssertEqual(reactor.currentState.createButtonState, .disabled)
        let image = result()
        reactor.send(.pickedPhoto(image, sourceData: image.data))
        XCTAssertEqual(reactor.currentState.createButtonState, .enabled)
        reactor.send(.removePhoto(0))
        XCTAssertEqual(reactor.currentState.createButtonState, .disabled)
    }
    func testPhotoLimitAndReeditingPreserveSource() {
        let reactor = composer(VoteTestRepository())
        let image = result()
        for _ in 0..<4 { reactor.send(.pickedPhoto(image, sourceData: image.data)) }
        XCTAssertEqual(reactor.currentState.photos.count, 3)
        XCTAssertFalse(reactor.currentState.isPhotoPickerEnabled)
        reactor.send(.editedPhoto(0, image))
        XCTAssertEqual(reactor.currentState.photos[0].sourceData, image.data)
    }
    func testDraftRestoreAndDebouncedSave() async {
        let repository = VoteTestRepository()
        repository.pendingInfo = PendingVoteCreateInfo(category: .etc, linkURL: "", title: "임시 제목", price: "10,000", content: "작성하던 내용")
        let reactor = composer(repository)
        reactor.send(.viewDidLoad)
        XCTAssertEqual(reactor.currentState.presentation, .restore)
        reactor.send(.restorePending)
        XCTAssertEqual(reactor.currentState.title, "임시 제목")
        XCTAssertTrue(reactor.currentState.photos.isEmpty)
        reactor.send(.changeTitle("수정"))
        try? await Task.sleep(for: .milliseconds(650))
        XCTAssertEqual(repository.savedDrafts.last?.title, "수정")
        reactor.send(.confirmCancel)
        XCTAssertNil(repository.pendingInfo)
        XCTAssertEqual(repository.events.last?.name, "vote_create_abandoned")
    }
    func testPostUploadsAndClearsDraft() async {
        let repository = VoteTestRepository()
        let delegate = CreateVoteDelegateSpy()
        let reactor = composer(repository, delegate: delegate)
        delegate.onCreate = { _ in
            XCTAssertEqual(reactor.currentState.dismissEventID, 0)
            XCTAssertNil(repository.pendingInfo)
        }
        let image = result()
        reactor.send(.pickedPhoto(image, sourceData: image.data)); reactor.send(.selectCategory(.etc))
        reactor.send(.changeTitle("상품")); reactor.send(.changePrice("31900")); reactor.send(.postVote)
        await settle()
        XCTAssertEqual(delegate.feedIDs, [42])
        XCTAssertEqual(repository.uploadData.count, 1)
        XCTAssertEqual(repository.createdInfo?.images.first?.imageWidth, 120)
        XCTAssertEqual(repository.createdInfo?.images.first?.imageHeight, 80)
        XCTAssertEqual(reactor.currentState.dismissEventID, 1)
        XCTAssertEqual(repository.events.last?.name, "vote_create_completed")
    }
    func testFailedPostAndCancellationDoNotNotifyCreationDelegate() async {
        let repository = VoteTestRepository()
        repository.shouldFail = true
        let delegate = CreateVoteDelegateSpy()
        let reactor = composer(repository, delegate: delegate)
        let image = result()
        reactor.send(.pickedPhoto(image, sourceData: image.data))
        reactor.send(.selectCategory(.etc))
        reactor.send(.changeTitle("상품"))
        reactor.send(.changePrice("31900"))
        reactor.send(.postVote)
        await settle()
        XCTAssertTrue(delegate.feedIDs.isEmpty)
        XCTAssertEqual(reactor.currentState.dismissEventID, 0)
        reactor.send(.confirmCancel)
        XCTAssertEqual(reactor.currentState.dismissEventID, 1)
        XCTAssertTrue(delegate.feedIDs.isEmpty)
    }

    func testComposerDoesNotRetainCreationDelegate() {
        let repository = VoteTestRepository()
        var delegate: CreateVoteDelegateSpy? = CreateVoteDelegateSpy()
        weak var weakDelegate = delegate
        let reactor = composer(repository, delegate: delegate)
        delegate = nil
        XCTAssertNil(weakDelegate)
        withExtendedLifetime(reactor) {}
    }

    func testCreationRestoresHomeChromeAndRefreshesBothFeeds() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote(id: 42)]
        repository.myVotes = [VoteTestRepository.sampleVote(id: 42)]
        let reactor = home(repository)
        reactor.send(.setChromeVisible(false))
        XCTAssertFalse(reactor.currentState.showsChrome)
        XCTAssertTrue(repository.requests.isEmpty)
        reactor.send(.didCreateVote)
        await settle()
        XCTAssertTrue(reactor.currentState.showsChrome)
        XCTAssertEqual(reactor.currentState.selectedTab, .myVotes)
        XCTAssertEqual(repository.requests.map(\.mine), [false, true])
        XCTAssertEqual(reactor.currentState.feeds.map(\.id), ["42"])
        XCTAssertEqual(reactor.currentState.myFeeds.map(\.id), ["42"])
    }

    func testInvalidLinkDoesNotPost() async {
        let repository = VoteTestRepository()
        let reactor = composer(repository)
        reactor.send(.changeLink("잘못된 주소")); reactor.send(.postVote); await settle()
        XCTAssertNil(repository.createdInfo)
        XCTAssertEqual(reactor.currentState.createButtonState, .disabled)
        XCTAssertNotNil(reactor.currentState.snackBarEvent.item)
    }
    func testImageCropCommitAndBackCancel() {
        let reactor = ImageEditorReactor(sourceData: imageData())
        reactor.send(.enterCrop); reactor.send(.selectCropMode(.square))
        XCTAssertEqual(reactor.currentState.editingCropRect.width * 120, reactor.currentState.editingCropRect.height * 80, accuracy: 0.001)
        reactor.send(.back)
        XCTAssertNil(reactor.currentState.transform.cropRect)
        reactor.send(.enterCrop); reactor.send(.selectCropMode(.square)); reactor.send(.done)
        XCTAssertFalse(reactor.currentState.isCropping)
        XCTAssertEqual(reactor.currentState.workingImage.cgImage?.width, reactor.currentState.workingImage.cgImage?.height)
        reactor.send(.done)
        XCTAssertTrue(reactor.currentState.result!.data.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }
    func testImageRotationKeepsCropAndRestoresFromOriginal() async {
        let data = imageData()
        let reactor = ImageEditorReactor(sourceData: data, transform: VoteImageTransform(cropRect: CGRect(x: 0, y: 0, width: 0.5, height: 1)))
        reactor.send(.rotateLeft)
        XCTAssertTrue(reactor.currentState.isRotationAnimating)
        try? await Task.sleep(for: .milliseconds(260))
        XCTAssertEqual(reactor.currentState.transform.rotationQuarterTurns, 1)
        XCTAssertEqual(reactor.currentState.sourceImage.cgImage?.width, 80)
        let restored = ImageEditorReactor(sourceData: data, transform: reactor.currentState.transform)
        XCTAssertEqual(restored.currentState.workingImage.cgImage?.width, reactor.currentState.workingImage.cgImage?.width)
        XCTAssertEqual(restored.currentState.workingImage.cgImage?.height, reactor.currentState.workingImage.cgImage?.height)
    }
    func testCropAnchorsStayWithinBoundsAndMaintainRatio() {
        let geometry = VoteCropGeometry(sourceImage: UIImage(data: imageData())!)
        for mode in VoteCropMode.allCases {
            let anchors = geometry.maximumCenteredAnchors(for: mode)
            for handle in VoteCropHandle.allCases {
                let crop = mode.fixedAspectRatio.map { geometry.dragAnchorWithFixedRatio(handle, from: anchors, delta: CGPoint(x: 2, y: -2), fixedAspectRatio: $0) } ?? geometry.dragAnchorFreely(handle, from: anchors, delta: CGPoint(x: 2, y: -2))
                XCTAssertGreaterThanOrEqual(crop.minX, -0.0001); XCTAssertGreaterThanOrEqual(crop.minY, -0.0001)
                XCTAssertLessThanOrEqual(crop.maxX, 1.0001); XCTAssertLessThanOrEqual(crop.maxY, 1.0001)
                if let ratio = mode.fixedAspectRatio { XCTAssertEqual(crop.width * 120 / (crop.height * 80), ratio, accuracy: 0.001) }
            }
        }
    }
    func testImageViewerPageAndChromeState() {
        let reactor = FullScreenImageReactor(imageURLs: ["a", "b"], initialIndex: 1)
        XCTAssertEqual(reactor.currentState.currentIndex, 1)
        reactor.send(.toggleChrome); XCTAssertFalse(reactor.currentState.showsChrome)
        reactor.send(.selectPage(0)); XCTAssertEqual(reactor.currentState.currentIndex, 0)
        reactor.send(.close); XCTAssertEqual(reactor.currentState.dismissEventID, 1)
    }
}

private extension Domain.Vote {
    static func sampleVote(authorID: Int = 2) -> Domain.Vote { VoteTestRepository.sampleVote(authorID: authorID) }
}

@MainActor
private final class CreateVoteDelegateSpy: CreateVoteDelegate {
    var feedIDs: [Int] = []
    var onCreate: ((Int) -> Void)?

    func didCreateVote(feedID: Int) {
        feedIDs.append(feedID)
        onCreate?(feedID)
    }
}

extension VoteMigrationTests {
    func testExpiredFeedCannotVoteAndDeadlineSurvivesCommentUpdates() {
        let deadline = Date(timeIntervalSinceNow: -1)
        let feed = VoteFeedData(id: "42", userName: "작성자", userProfileImageURL: "", category: "기타", timeAgo: "방금 전", content: "내용", productImageURLs: [], price: "100", voteOptions: [.init(id: 0, text: "사", voteCount: 1)], voteClosedAt: deadline)
        XCTAssertFalse(feed.canVote)
        XCTAssertTrue(feed.isExpired)
        XCTAssertEqual(feed.withComments(count: 2, preview: nil).voteClosedAt, deadline)
    }
}
