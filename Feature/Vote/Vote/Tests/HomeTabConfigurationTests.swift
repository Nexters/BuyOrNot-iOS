//
//  HomeTabConfigurationTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/12/11.
//

import Domain
import XCTest
@testable import Vote

@MainActor
final class HomeTabConfigurationTests: XCTestCase {
    func testRemoteValuesPreserveOrderAndIgnoreDuplicatesAndUnknownCategories() {
        XCTAssertEqual(
            HomeTabConfiguration(remoteValue: " FOOD , ,CHIIKAWA,UNKNOWN,food,FOOD,CHIIKAWA,").extraCategories,
            [.food, .chiikawa]
        )
        XCTAssertEqual(HomeTabConfiguration(remoteValue: "CHIIKAWA").extraCategories, [.chiikawa])
        XCTAssertTrue(HomeTabConfiguration(remoteValue: "").extraCategories.isEmpty)
        XCTAssertTrue(HomeTabConfiguration(remoteValue: " ,unknown,chiikawa, ").extraCategories.isEmpty)
    }

    func testEmptyConfigurationKeepsFixedTabsAndRejectsHiddenTabSelection() async {
        let repository = VoteTestRepository()
        repository.extraHomeTabCategories = []
        let reactor = home(repository)
        XCTAssertEqual(reactor.currentState.visibleTabs, [.voteFeed, .hot, .myVotes])
        reactor.send(.viewDidLoad)
        await eventually { reactor.currentState.feedPhase == .success }
        XCTAssertEqual(reactor.currentState.visibleTabs, [.voteFeed, .hot, .myVotes])
        let requestCount = repository.requests.count

        reactor.send(.selectTab(.category(.chiikawa)))

        XCTAssertEqual(reactor.currentState.selectedTab, .voteFeed)
        XCTAssertEqual(repository.requests.count, requestCount)
    }

    func testDelayedConfigurationDoesNotBlockFeedsOrChangeSelectedTab() async {
        let repository = VoteTestRepository()
        let started = expectation(description: "Remote config fetch starts")
        var response: CheckedContinuation<[FeedCategory], Never>?
        repository.homeTabConfigLoader = {
            await withCheckedContinuation { continuation in
                response = continuation
                started.fulfill()
            }
        }
        let reactor = home(repository)
        reactor.send(.viewDidLoad)
        await fulfillment(of: [started], timeout: 2)
        await eventually { reactor.currentState.feedPhase == .success }
        XCTAssertEqual(reactor.currentState.visibleTabs, [.voteFeed, .hot, .myVotes])
        reactor.send(.selectTab(.hot))

        response?.resume(returning: [.food, .chiikawa])
        await eventually { reactor.currentState.visibleTabs.count == 5 }

        XCTAssertEqual(reactor.currentState.visibleTabs, [.voteFeed, .hot, .category(.food), .category(.chiikawa), .myVotes])
        XCTAssertEqual(reactor.currentState.selectedTab, .hot)
        reactor.send(.selectTab(.category(.food)))
        await eventually { repository.requests.last?.category == FeedCategory.food.rawValue }
        XCTAssertEqual(reactor.currentState.selectedTab, .category(.food))
        XCTAssertNil(repository.requests.last?.status)
        XCTAssertFalse(reactor.currentState.selectedTab.showsCategoryFilters)
    }

    func testCreateNudgeRemainsEligibleAcrossFeedAndConfiguredCategoryTabs() async {
        let repository = VoteTestRepository()
        repository.extraHomeTabCategories = [.food, .chiikawa]
        repository.votes = [VoteTestRepository.sampleVote(), VoteTestRepository.sampleVote(id: 43)]
        let reactor = home(repository)
        XCTAssertFalse(reactor.canPresentCreateNudge)
        reactor.send(.viewDidLoad)
        await eventually {
            reactor.currentState.feedPhase == .success && reactor.currentState.visibleTabs.count == 5
        }
        XCTAssertTrue(reactor.canPresentCreateNudge)

        for category in [FeedCategory.chiikawa, .food] {
            reactor.send(.selectTab(.category(category)))
            await eventually { repository.requests.last?.category == category.rawValue }
            XCTAssertEqual(reactor.currentState.selectedTab, .category(category))
            XCTAssertTrue(reactor.canPresentCreateNudge)
        }

        reactor.send(.selectTab(.hot))
        XCTAssertFalse(reactor.canPresentCreateNudge)
        reactor.send(.selectTab(.myVotes))
        XCTAssertFalse(reactor.canPresentCreateNudge)
        reactor.send(.selectTab(.voteFeed))
        await eventually { reactor.currentState.feedPhase == .success }
        XCTAssertTrue(reactor.canPresentCreateNudge)
    }

    private func home(_ repository: VoteTestRepository) -> HomeReactor {
        HomeReactor(
            feedRepository: repository,
            notificationStore: VoteTestNotificationStore(),
            userRepository: repository,
            reportFeedRepository: repository,
            analytics: repository,
            homeTabConfigRepository: repository,
            argument: .init(navigator: repository)
        )
    }

    private func eventually(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<200 {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("Expected home state was not reached", file: file, line: line)
    }
}
