//
//  VoteTestDoubles.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import Core
import Domain
import SharedStore
import UIKit
@testable import Vote

final class VoteTestRepository: HomeTabConfigRepository, CommentRepository, FeedRepository, UserRepository, UploadsRepository, PendingVoteCreateInfoRepository, ReportFeedRepository, AnalyticsTracking, VoteNavigator {
    enum TestError: Error { case failed }
    func updateProfile(nickname: String?, profileImage: String?) async throws -> User { throw TestError.failed }
    func createAiDraft(s3ObjectKeys: [String]) async throws -> FeedAiDraft { throw TestError.failed }
    var extraHomeTabCategories: [FeedCategory] = [.chiikawa]
    var homeTabConfigLoader: (() async -> [FeedCategory])?
    func getExtraHomeTabCategories() async -> [FeedCategory] {
        if let homeTabConfigLoader { return await homeTabConfigLoader() }
        return extraHomeTabCategories
    }
    var votes: [Domain.Vote] = []
    var myVotes: [Domain.Vote] = []
    var shouldFail = false
    var nextCursor: Int?
    var hasNext = false
    var requests: [(mine: Bool, cursor: Int?, status: String?, category: String?)] = []
    var hotRequests: [(cursor: String?, category: String?)] = []
    var feedLoader: ((Bool, Int?, String?, String?) async throws -> VotePage)?
    var deletedIDs: [Int] = []
    var reportedIDs: [Int] = []
    var blockedIDs: [Int] = []
    var submittedChoices: [VoteChoice] = []
    var voteLoader: ((Int, VoteChoice) async throws -> VoteResult)?
    var createdInfo: VoteCreateInfo?
    var uploadData: [Data] = []
    var pendingInfo: PendingVoteCreateInfo?
    var savedDrafts: [PendingVoteCreateInfo] = []
    var reportFeed: ReportFeed?
    var events: [(name: String, properties: AnalyticsProperties)] = []
    var destinations: [String] = []

    func getVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage {
        requests.append((false, cursor, feedStatus, category))
        if let feedLoader { return try await feedLoader(false, cursor, feedStatus, category) }
        if shouldFail { throw TestError.failed }
        return VotePage(votes: votes, nextCursor: nextCursor, hasNext: hasNext)
    }
    func getMyVoteFeeds(cursor: Int?, size: Int, feedStatus: String?, category: String?) async throws -> VotePage {
        requests.append((true, cursor, feedStatus, category))
        if let feedLoader { return try await feedLoader(true, cursor, feedStatus, category) }
        if shouldFail { throw TestError.failed }
        return VotePage(votes: myVotes, nextCursor: nil, hasNext: false)
    }
    func postVoteFeed(info: VoteCreateInfo) async throws -> Int {
        if shouldFail { throw TestError.failed }
        createdInfo = info
        return 42
    }
    func voteFeed(feedId: Int, choice: VoteChoice) async throws -> VoteResult {
        submittedChoices.append(choice)
        if let voteLoader { return try await voteLoader(feedId, choice) }
        if shouldFail { throw TestError.failed }
        return VoteResult(feedId: feedId, choice: choice, yesCount: 10, noCount: 5, totalCount: 15)
    }
    func reportVoteFeed(feedId: Int) async throws { if shouldFail { throw TestError.failed }; reportedIDs.append(feedId) }
    func deleteVoteFeed(feedId: Int) async throws { if shouldFail { throw TestError.failed }; deletedIDs.append(feedId) }
    var detailRequests: [Int] = []
    func getFeedDetail(feedId: Int) async throws -> Domain.Vote { detailRequests.append(feedId); if shouldFail { throw TestError.failed }; return votes.first ?? Self.sampleVote(id: feedId) }
    func cacheUser(_ user: User) {}
    func clearCachedUser() {}
    func getMe() async throws -> User { getCachedUser()! }
    var cachedUserOverride: User?
    func getCachedUser() -> User? { cachedUserOverride ?? User(id: 1, nickname: "테스트", profileImage: "", socialAccount: "KAKAO", email: "") }
    func postAppOpen() async throws {}
    func updateFCMToken(_ token: String) async throws {}
    func deleteAccount() async throws {}
    func blockUser(userId: Int) async throws { if shouldFail { throw TestError.failed }; blockedIDs.append(userId) }
    func getBlockedUsers() async throws -> [BlockedUser] { [] }
    func unblockUser(userId: Int) async throws {}
    func postUploadImage(data: Data, fileName: String, contentType: String) async throws -> ImageInfo {
        if shouldFail { throw TestError.failed }
        uploadData.append(data)
        return ImageInfo(uploadUrl: "", s3ObjectKey: fileName, viewUrl: "")
    }
    func savePendingVoteCreateInfo(_ info: PendingVoteCreateInfo) { savedDrafts.append(info); pendingInfo = info }
    func getPendingVoteCreateInfo() -> PendingVoteCreateInfo? { pendingInfo }
    func removePendingVoteCreateInfo() { pendingInfo = nil }
    func saveReportFeed(_ feed: ReportFeed) { reportFeed = feed }
    func getReportFeed() -> ReportFeed? { reportFeed }
    func removeReportFeed() { reportFeed = nil }
    func track(name: String, properties: AnalyticsProperties) { events.append((name, properties)) }
    func setUserId(_ userId: String?) {}
    func navigateToHome() { destinations.append("home") }
    func navigateToNotification() { destinations.append("notification") }
    func navigateToMyPage() { destinations.append("myPage") }
    func presentCreateVote() { destinations.append("createVote") }
    var commentDestinations: [(id: Int, focusInput: Bool)] = []
    func navigateToFeedComments(feedId: Int, focusInput: Bool) {
        commentDestinations.append((feedId, focusInput))
    }
    func navigateToFeedDetail(feedId: Int) { destinations.append("feed:\(feedId)") }

    var commentLoader: ((Int?, CommentSort) async throws -> CommentPage)?
    var comments: [Comment] = []
    var commentFailure: CommentFailure?
    var commentRequests: [(cursor: Int?, sort: CommentSort, size: Int?)] = []
    var likeRequests: [(id: Int, isLiked: Bool)] = []
    var likeLoader: ((Int, Bool) async throws -> CommentLikeState)?
    func setCommentLike(feedId: Int, commentId: Int, isLiked: Bool) async throws -> CommentLikeState {
        likeRequests.append((commentId, isLiked))
        if let likeLoader { return try await likeLoader(commentId, isLiked) }
        if shouldFail { throw TestError.failed }
        return CommentLikeState(likeCount: isLiked ? 1 : 0, isLiked: isLiked)
    }
    var postedContents: [String] = []
    var deletedComments: [Int] = []
    var reportedComments: [Int] = []
    var nextCommentCursor: Int?
    var hasNextComments = false
    func getComments(feedId: Int, cursor: Int?, size: Int?, sort: CommentSort) async throws -> CommentPage {
        commentRequests.append((cursor, sort, size))
        if let commentLoader { return try await commentLoader(cursor, sort) }
        if shouldFail { throw TestError.failed }
        return CommentPage(comments: comments, nextCursor: nextCommentCursor, hasNext: hasNextComments)
    }
    func postComment(feedId: Int, content: String) async throws -> Int {
        postedContents.append(content)
        if let commentFailure { throw commentFailure }
        return 101
    }
    func postGuestComment(feedId: Int, info: GuestCommentCreateInfo, deviceId: String?) async throws -> Int { throw TestError.failed }
    func deleteComment(feedId: Int, commentId: Int) async throws {
        if let commentFailure { throw commentFailure }
        deletedComments.append(commentId)
    }
    func deleteGuestComment(feedId: Int, commentId: Int, password: String) async throws { throw TestError.failed }
    func reportComment(feedId: Int, commentId: Int) async throws {
        if let commentFailure { throw commentFailure }
        reportedComments.append(commentId)
    }

    static func sampleVote(id: Int = 42, authorID: Int = 2, commentCount: Int = 0, latestComment: CommentPreview? = nil) -> Domain.Vote {
        Domain.Vote(feedId: id, content: "고민 이유를 자세히 적어봤어요.", price: 31900, category: .etc, yesCount: 10, noCount: 5, voteStatus: .open, images: [], author: FeedAuthor(id: authorID, nickname: "테스트 사용자", profileImage: ""), createdAt: DateComponents(year: 2026, month: 10, day: 5), hasVoted: false, myVoteChoice: nil, link: "https://example.com/product", title: "이 상품 살까요?", commentCount: commentCount, latestComment: latestComment)
    }
}

final class VoteTestNotificationStore: NotificationStoreType {
    private let items = CurrentValueSubject<[AppNotification], Never>([])
    private let phase = CurrentValueSubject<NotificationStoreState, Never>(.loaded)
    var notifications: [AppNotification] { items.value }
    var state: NotificationStoreState { phase.value }
    var unreadCount: Int { notifications.filter { !$0.isRead }.count }
    var unreadCountPublisher: AnyPublisher<Int, Never> { items.map { $0.filter { !$0.isRead }.count }.eraseToAnyPublisher() }
    var notificationsPublisher: AnyPublisher<[AppNotification], Never> { items.eraseToAnyPublisher() }
    var statePublisher: AnyPublisher<NotificationStoreState, Never> { phase.eraseToAnyPublisher() }
    var readIDs: [String] = []
    var refreshCount = 0
    func refresh(force: Bool) async { refreshCount += 1 }
    func markAsRead(id: String) async { readIDs.append(id) }
    func remove(id: String) async {}
    func clear() async { items.send([]) }
    func update(_ notifications: [AppNotification], state: NotificationStoreState = .loaded) { phase.send(state); items.send(notifications) }
}

extension VoteTestRepository {
    func getHotVoteFeeds(cursor: String?, size: Int, category: String?) async throws -> HotVotePage {
        hotRequests.append((cursor, category))
        if shouldFail { throw TestError.failed }
        return HotVotePage(votes: votes, nextCursor: nil, hasNext: false)
    }
    func getReplies(feedId: Int, commentId: Int, cursor: Int?, size: Int?) async throws -> CommentPage {
        try await getComments(feedId: feedId, cursor: cursor, size: size, sort: .registered)
    }
    func postReply(feedId: Int, commentId: Int, content: String) async throws -> Int {
        try await postComment(feedId: feedId, content: content)
    }
}
