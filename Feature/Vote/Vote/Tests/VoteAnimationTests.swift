//
//  VoteAnimationTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/12.
//

import Domain
import DesignSystem
import UIKit
import XCTest
@testable import Vote

@MainActor
final class VoteAnimationTests: XCTestCase {
    private func home(_ repository: VoteTestRepository) -> HomeReactor {
        HomeReactor(
            feedRepository: repository, notificationStore: VoteTestNotificationStore(), userRepository: repository,
            reportFeedRepository: repository, analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
    }
    private func eventually(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<200 {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("State did not settle", file: file, line: line)
    }
    private func descendants(_ view: UIView) -> [UIView] {
        view.subviews.flatMap {
            [$0] + descendants($0)
        }
    }
    private func controls(_ controller: UIViewController) -> [VoteOptionControl] {
        descendants(controller.view).compactMap {
            $0 as? VoteOptionControl
        }
    }
    private func displayedWidth(_ control: VoteOptionControl) throws -> CGFloat {
        let fill = try XCTUnwrap(
            control.subviews.first {
                !($0 is UIStackView)
            })
        return fill.layer.presentation()?.bounds.width ?? fill.bounds.width
    }

    private func albumFixture() throws -> (controller: VoteAlbumViewController, collection: UICollectionView, window: UIWindow, state: VoteAlbumViewModel.State) {
        let controller = VoteAlbumViewController(
            maximumCount: 3, onBack: { _ in }, onConfirmStarted: { _, _ in },
            onPreparationFailed: {}, onConfirm: { _, _ in }, onCancelAi: {})
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        let collection = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UICollectionView }.first)
        let size = CGSize(width: 120, height: 120)
        let data = UIGraphicsImageRenderer(size: size).pngData { context in
            UIColor.red.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        var state = VoteAlbumViewModel.State()
        state.photos = (0..<3).map { _ in
            .captured(CreateVotePhoto(data: data, sourceData: data, transform: VoteImageTransform()))
        }
        controller.render(state)
        controller.view.layoutIfNeeded()
        collection.layoutIfNeeded()
        return (controller, collection, window, state)
    }

    func testAlbumSelectionKeepsThumbnailsAndRenumbersRemainingSelections() throws {
        let fixture = try albumFixture()
        defer { fixture.window.isHidden = true }
        var state = fixture.state
        let paths = state.photos.indices.map { IndexPath(item: $0 + 1, section: 0) }
        let cells = try paths.map { try XCTUnwrap(fixture.collection.cellForItem(at: $0)) }
        let images = try cells.map { cell in
            try XCTUnwrap(descendants(cell).compactMap { ($0 as? UIImageView)?.image }.first)
        }

        for selection in [[state.photos[0].id], [state.photos[0].id, state.photos[1].id], [state.photos[1].id]] {
            state.selectedIDs = selection
            fixture.controller.render(state)
            fixture.collection.layoutIfNeeded()
            for index in paths.indices {
                let cell = try XCTUnwrap(fixture.collection.cellForItem(at: paths[index]))
                XCTAssertTrue(cell === cells[index])
                XCTAssertTrue(descendants(cell).compactMap { ($0 as? UIImageView)?.image }.first === images[index])
            }
        }
        XCTAssertEqual(cells[0].accessibilityLabel, "사진 선택")
        XCTAssertEqual(cells[1].accessibilityLabel, "선택한 사진 1번")
        XCTAssertEqual(descendants(cells[1]).compactMap { $0 as? UILabel }.last?.text, "1")
    }

    func testAlbumPreparationAndAiPhaseChangesKeepThumbnailsAndOverlay() throws {
        let fixture = try albumFixture()
        defer { fixture.window.isHidden = true }
        var state = fixture.state
        state.selectedIDs = [state.photos[0].id]
        fixture.controller.render(state)
        let path = IndexPath(item: 1, section: 0)
        let cell = try XCTUnwrap(fixture.collection.cellForItem(at: path))
        let image = try XCTUnwrap(descendants(cell).compactMap { ($0 as? UIImageView)?.image }.first)

        state.isLoading = true
        fixture.controller.render(state)
        fixture.controller.setAiWriting(phase: .uploading, imageCount: 1)
        let overlay = try XCTUnwrap(fixture.controller.view.subviews.compactMap { $0 as? VoteAiWritingView }.first)
        state.isLoading = false
        fixture.controller.render(state)
        fixture.controller.setAiWriting(phase: .uploading, imageCount: 1)
        fixture.controller.setAiWriting(phase: .drafting, imageCount: 1)
        fixture.controller.view.layoutIfNeeded()
        fixture.collection.layoutIfNeeded()

        XCTAssertTrue(fixture.collection.cellForItem(at: path) === cell)
        XCTAssertTrue(descendants(cell).compactMap { ($0 as? UIImageView)?.image }.first === image)
        XCTAssertTrue(fixture.controller.view.subviews.compactMap { $0 as? VoteAiWritingView }.first === overlay)
        fixture.controller.setAiWriting(phase: nil, imageCount: 1)
        XCTAssertNil(overlay.superview)
    }

    func testHomeOptimisticVoteHasOneRequestAndDoesNotDoubleCountResponse() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        var response: CheckedContinuation<VoteResult, Error>?
        repository.voteLoader = { id, choice in
            try await withCheckedThrowingContinuation {
                response = $0
            }
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        reactor.send(.vote("42", 0))
        reactor.send(.vote("42", 1))
        let pending = reactor.currentState.feeds.first
        XCTAssertEqual(pending?.selectedVoteId, 0)
        XCTAssertEqual(pending?.voteOptions.map(\.voteCount), [11, 5])
        XCTAssertTrue(pending?.isSubmittingVote == true)
        XCTAssertFalse(pending?.hasVoted == true)
        await eventually {
            response != nil
        }
        XCTAssertEqual(repository.submittedChoices, [.yes])
        response?.resume(returning: VoteResult(feedId: 42, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15))
        await eventually {
            reactor.currentState.feeds.first?.hasVoted == true
        }
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [11, 5])
        XCTAssertFalse(reactor.currentState.feeds.first?.isSubmittingVote == true)
    }

    func testFeedRefreshPreservesPendingChoiceAndRequestGuard() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        var response: CheckedContinuation<VoteResult, Error>?
        repository.voteLoader = { _, _ in
            try await withCheckedThrowingContinuation {
                response = $0
            }
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        reactor.send(.vote("42", 0))
        await eventually {
            response != nil
        }
        reactor.send(.retry)
        await eventually {
            repository.requests.count == 2
        }
        XCTAssertEqual(reactor.currentState.feeds.first?.selectedVoteId, 0)
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [11, 5])
        XCTAssertTrue(reactor.currentState.feeds.first?.isSubmittingVote == true)
        reactor.send(.vote("42", 1))
        XCTAssertEqual(repository.submittedChoices, [.yes])
        response?.resume(returning: VoteResult(feedId: 42, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15))
        await eventually {
            reactor.currentState.feeds.first?.hasVoted == true
        }
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [11, 5])
    }

    func testFailedVoteRollsBackAndAllowsRetry() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        repository.shouldFail = true
        reactor.send(.vote("42", 0))
        await eventually {
            reactor.currentState.snackBarEvent.id > 0
        }
        XCTAssertNil(reactor.currentState.feeds.first?.selectedVoteId)
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [10, 5])
        XCTAssertTrue(reactor.currentState.feeds.first?.canVote == true)
        repository.shouldFail = false
        reactor.send(.vote("42", 1))
        await eventually {
            reactor.currentState.feeds.first?.hasVoted == true
        }
        XCTAssertEqual(reactor.currentState.feeds.first?.selectedVoteId, 1)
        XCTAssertEqual(repository.submittedChoices, [.yes, .no])
    }

    func testDetailVoteUnlocksCommentsOnlyAfterConfirmationAndSynchronizesHome() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        let home = home(repository)
        home.send(.viewDidLoad)
        await eventually {
            home.currentState.feedPhase == .success
        }
        let delegate = VoteSyncDelegate(home: home)
        let detail = FeedDetailReactor(
            feedRepository: repository, userRepository: repository, commentRepository: repository,
            argument: .init(feedID: 42, voteDelegate: delegate))
        detail.send(.viewDidLoad)
        await eventually {
            detail.currentState.phase == .success
        }
        var response: CheckedContinuation<VoteResult, Error>?
        repository.voteLoader = { _, _ in
            try await withCheckedThrowingContinuation {
                response = $0
            }
        }
        detail.send(.vote(0))
        detail.send(.vote(1))
        XCTAssertTrue(detail.currentState.feed?.isSubmittingVote == true)
        XCTAssertFalse(detail.comments.currentState.canView)
        await eventually {
            response != nil
        }
        response?.resume(returning: VoteResult(feedId: 42, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15))
        await eventually {
            detail.currentState.feed?.hasVoted == true && home.currentState.feeds.first?.hasVoted == true
        }
        XCTAssertTrue(detail.comments.currentState.canWrite)
        XCTAssertEqual(home.currentState.feeds.first?.voteOptions, detail.currentState.feed?.voteOptions)
        XCTAssertEqual(home.currentState.feeds.first?.selectedVoteId, 0)
        XCTAssertEqual(repository.submittedChoices, [.yes])
        XCTAssertEqual(delegate.notifications, 1)
    }

    func testHomeKeepsCellAndProgressAnimationAcrossUnrelatedUpdates() async throws {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        var response: CheckedContinuation<VoteResult, Error>?
        repository.voteLoader = { _, _ in
            try await withCheckedThrowingContinuation {
                response = $0
            }
        }
        let reactor = home(repository)
        let controller = HomeViewController(reactor: reactor)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
        }
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        reactor.send(.closeBanner)
        try? await Task.sleep(for: .milliseconds(80))
        controller.view.layoutIfNeeded()
        let control = try XCTUnwrap(controls(controller).first)
        control.sendActions(for: .touchUpInside)
        await eventually {
            response != nil
        }
        try? await Task.sleep(for: .milliseconds(100))
        let target = control.bounds.width * 0.69
        let firstWidth = try displayedWidth(control)
        XCTAssertGreaterThan(firstWidth, 0)
        XCTAssertLessThan(firstWidth, target)
        reactor.send(.notificationCountChanged(3))
        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertTrue(controls(controller).first === control)
        let laterWidth = try displayedWidth(control)
        XCTAssertGreaterThanOrEqual(laterWidth, firstWidth)
        XCTAssertLessThan(laterWidth, target)
        response?.resume(returning: VoteResult(feedId: 42, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15))
        try? await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(try displayedWidth(control), target, accuracy: 1 / window.screen.scale)
        XCTAssertTrue(controls(controller).first === control)
    }

    func testDetailKeepsProgressControlWhileCommentsUnlockAndLoad() async throws {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42))
        let controller = FeedDetailViewController(reactor: reactor)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
        }
        await eventually {
            reactor.currentState.phase == .success
        }
        try? await Task.sleep(for: .milliseconds(80))
        controller.view.layoutIfNeeded()
        let control = try XCTUnwrap(controls(controller).first)
        control.sendActions(for: .touchUpInside)
        await eventually {
            reactor.currentState.feed?.hasVoted == true && !reactor.comments.currentState.isLoading
        }
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(controls(controller).first === control)
        XCTAssertFalse(control.isEnabled)
        XCTAssertTrue(reactor.comments.currentState.canView)
    }

    func testCellReuseShowsAnotherFeedsExistingResultWithoutReplayingAnimation() async throws {
        let host = UIViewController()
        let feedView = VoteFeedView()
        host.view.addSubview(feedView)
        feedView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            feedView.leadingAnchor.constraint(equalTo: host.view.leadingAnchor), feedView.trailingAnchor.constraint(equalTo: host.view.trailingAnchor),
            feedView.topAnchor.constraint(equalTo: host.view.topAnchor, constant: 100)
        ])
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
        }
        let mapper = VoteFeedMapper(currentUserId: 1)
        let initial = mapper.make(VoteTestRepository.sampleVote())
        feedView.setConfiguration(.init(data: initial, showDivider: false, useThreadLayout: false, delegate: nil))
        host.view.layoutIfNeeded()
        feedView.setConfiguration(
            .init(data: initial.beginningVote(optionID: 0, profileImageURL: nil), showDivider: false, useThreadLayout: false, delegate: nil))
        try? await Task.sleep(for: .milliseconds(100))
        let other = mapper.applying(
            VoteResult(feedId: 43, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15),
            to: mapper.make(VoteTestRepository.sampleVote(id: 43)), selectedOptionId: 0)
        feedView.setConfiguration(.init(data: other, showDivider: false, useThreadLayout: false, delegate: nil))
        host.view.layoutIfNeeded()
        let control = try XCTUnwrap(controls(host).first)
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * 0.69, accuracy: 0.5)
    }

    func testAlreadyVotedFeedDoesNotAnimateWhenRenderedAgain() async throws {
        let host = UIViewController()
        let feedView = VoteFeedView()
        host.view.addSubview(feedView)
        feedView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            feedView.leadingAnchor.constraint(equalTo: host.view.leadingAnchor),
            feedView.trailingAnchor.constraint(equalTo: host.view.trailingAnchor),
            feedView.topAnchor.constraint(equalTo: host.view.topAnchor, constant: 100)
        ])
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let mapper = VoteFeedMapper(currentUserId: 1)
        let initial = mapper.applying(
            VoteResult(feedId: 42, choice: .yes, yesCount: 10, noCount: 5, totalCount: 15),
            to: mapper.make(VoteTestRepository.sampleVote()), selectedOptionId: 0)
        feedView.setConfiguration(.init(data: initial, showDivider: false, delegate: nil))
        host.view.layoutIfNeeded()
        let control = try XCTUnwrap(controls(host).first)
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * 0.69, accuracy: 0.5)

        // Even if refreshed data changes the counts, an existing result must not animate.
        let refreshed = mapper.applying(
            VoteResult(feedId: 42, choice: .yes, yesCount: 20, noCount: 5, totalCount: 25),
            to: initial, selectedOptionId: 0)
        feedView.setConfiguration(.init(data: refreshed, showDivider: false, delegate: nil))
        host.view.layoutIfNeeded()
        let total = refreshed.voteOptions.reduce(0) { $0 + $1.voteCount }
        let percent = round(Double(refreshed.voteOptions[0].voteCount) / Double(total) * 100)
        XCTAssertTrue(controls(host).first === control)
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * CGFloat(percent / 100), accuracy: 0.5)
    }

    func testProgressControlRetargetsFromVisibleWidthWhenExplicitlyAnimated() async throws {
        let host = UIViewController()
        let control = VoteOptionControl()
        host.view.addSubview(control)
        control.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            control.leadingAnchor.constraint(equalTo: host.view.leadingAnchor, constant: 20),
            control.trailingAnchor.constraint(equalTo: host.view.trailingAnchor, constant: -20),
            control.topAnchor.constraint(equalTo: host.view.topAnchor, constant: 150)
        ])
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer {
            window.isHidden = true
        }
        let option = VoteOption(id: 0, text: "사! 가즈아!", voteCount: 5)
        control.setConfiguration(
            .init(option: option, percent: 50, showResults: true, black: true, plain: false, selected: true, isEnabled: false, animated: false, delegate: nil))
        host.view.layoutIfNeeded()
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * 0.5, accuracy: 0.5)
        control.setConfiguration(
            .init(option: option, percent: 90, showResults: true, black: true, plain: false, selected: true, isEnabled: false, animated: true, delegate: nil))
        try? await Task.sleep(for: .milliseconds(120))
        let beforeRetarget = try displayedWidth(control)
        control.setConfiguration(
            .init(option: option, percent: 70, showResults: true, black: true, plain: false, selected: true, isEnabled: false, animated: true, delegate: nil))
        XCTAssertEqual(try displayedWidth(control), beforeRetarget, accuracy: 2)
        try? await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * 0.7, accuracy: 0.5)
        control.setConfiguration(
            .init(option: option, percent: 30, showResults: true, black: true, plain: false, selected: true, isEnabled: false, animated: true, delegate: nil))
        try? await Task.sleep(for: .milliseconds(100))
        XCTAssertGreaterThan(try displayedWidth(control), control.bounds.width * 0.3)
        try? await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(try displayedWidth(control), control.bounds.width * 0.3, accuracy: 0.5)
    }
}

@MainActor
private final class VoteSyncDelegate: FeedVoteDelegate {
    let home: HomeReactor
    var notifications = 0
    init(home: HomeReactor) {
        self.home = home
    }
    func didVote(result: VoteResult, optionID: Int) {
        notifications += 1
        home.send(.synchronizeVote(result, optionID))
    }
}
