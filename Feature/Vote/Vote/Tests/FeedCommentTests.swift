//
//  FeedCommentTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/11.
//

import Combine
import Core
import DesignSystem
import Domain
import UIKit
import XCTest
@testable import Vote

@MainActor
final class FeedCommentTests: XCTestCase {
    private func context(owner: Bool = false, guest: Bool = false, voted: Bool = true, closed: Bool = false, count: Int = 2) -> FeedCommentContext {
        .init(isOwner: owner, isGuest: guest, hasVoted: voted, isClosed: closed, selectedVoteID: voted ? 0 : nil, profileImageURL: nil, count: count)
    }
    private func comment(_ id: Int, mine: Bool = false, author: Bool = false, choice: VoteChoice? = .yes, replyCount: Int? = nil, replies: [Comment] = [], content: String = "구매해 봤는데 만족해요!") -> Comment {
        .init(
            id: id, authorType: .member, nickname: "댓글 사용자", profileImage: nil, content: content,
            isMine: mine, isAuthor: author, voteChoice: choice, createdAt: Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: Date()), replies: replies, replyCount: replyCount)
    }
    private func eventually(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<200 {
            if condition() { return }
            try? await Task.sleep(for: .milliseconds(10))
        }
        XCTFail("State did not settle", file: file, line: line)
    }

    func testCommentPermissionsAllowMembersToWriteAfterClosing() async {
        let repository = VoteTestRepository()
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context(voted: false)))
        reactor.send(.changeInput("의견"))
        reactor.send(.submit)
        XCTAssertFalse(reactor.currentState.canView)
        XCTAssertFalse(reactor.currentState.canWrite)
        XCTAssertTrue(repository.commentRequests.isEmpty)
        XCTAssertTrue(repository.postedContents.isEmpty)

        reactor.send(.configure(context(owner: true, voted: false)))
        await eventually {
            !reactor.currentState.isLoading
        }
        XCTAssertTrue(reactor.currentState.canWrite)
        XCTAssertTrue(reactor.currentState.canSubmit)

        reactor.send(.configure(context(guest: true)))
        await eventually {
            !reactor.currentState.isLoading
        }
        XCTAssertTrue(reactor.currentState.canView)
        XCTAssertFalse(reactor.currentState.canWrite)
        reactor.send(.configure(context(voted: false, closed: true)))
        await eventually {
            !reactor.currentState.isLoading
        }
        XCTAssertTrue(reactor.currentState.canView)
        XCTAssertTrue(reactor.currentState.canWrite)
        XCTAssertTrue(reactor.currentState.canSubmit)

        reactor.send(.configure(context(guest: true, voted: false, closed: true)))
        await eventually {
            !reactor.currentState.isLoading
        }
        XCTAssertTrue(reactor.currentState.canView)
        XCTAssertFalse(reactor.currentState.canWrite)
        reactor.send(.submit)
        XCTAssertTrue(repository.postedContents.isEmpty)
    }

    func testClosedFeedAcceptsCommentsFromOwnerVoterAndNonVoter() async {
        for context in [context(owner: true, voted: false, closed: true), context(closed: true), context(voted: false, closed: true)] {
            let repository = VoteTestRepository()
            let delegate = CommentDelegateSpy()
            let reactor = FeedCommentReactor(repository: repository, feedID: 42, delegate: delegate)
            reactor.send(.configure(context))
            await eventually {
                !reactor.currentState.isLoading
            }
            reactor.send(.changeInput("마감 후 의견"))
            reactor.send(.submit)
            await eventually {
                reactor.currentState.noticeID > 0 && !reactor.currentState.isLoading
            }
            XCTAssertEqual(repository.postedContents, ["마감 후 의견"])
            XCTAssertEqual(reactor.currentState.input, "")
            XCTAssertEqual(reactor.currentState.count, context.count + 1)
            XCTAssertEqual(repository.commentRequests.last?.sort, .latest)
            XCTAssertEqual(delegate.feedIDs, [42])
        }
    }

    func testInputLimitsUseUTF16AndPreserveEmoji() {
        XCTAssertEqual(FeedCommentReactor.limitInput(String(repeating: "가", count: 301)).utf16.count, 300)
        let edge = String(repeating: "가", count: 299) + "👍"
        XCTAssertEqual(FeedCommentReactor.limitInput(edge), String(repeating: "가", count: 299))
        XCTAssertEqual(FeedCommentReactor.limitInput(String(repeating: "👍", count: 151)).utf16.count, 300)
    }

    func testPostingTrimsInputPreventsDoubleSubmitAndReloadsLatest() async {
        let repository = VoteTestRepository()
        let delegate = CommentDelegateSpy()
        let reactor = FeedCommentReactor(repository: repository, feedID: 42, delegate: delegate)
        reactor.send(.configure(context()))
        await eventually {
            !reactor.currentState.isLoading
        }
        reactor.send(.changeInput("   좋은 선택이에요!  \n"))
        reactor.send(.submit)
        reactor.send(.submit)
        await eventually {
            reactor.currentState.noticeID > 0 && !reactor.currentState.isLoading
        }
        XCTAssertEqual(repository.postedContents, ["좋은 선택이에요!"])
        XCTAssertEqual(reactor.currentState.input, "")
        XCTAssertEqual(reactor.currentState.count, 3)
        XCTAssertEqual(reactor.currentState.sort, .latest)
        XCTAssertEqual(repository.commentRequests.last?.sort, .latest)
        XCTAssertEqual(delegate.feedIDs, [42])
    }

    func testServerModerationMessageBlocksUntilInputActuallyChanges() async {
        for code in [CommentErrorCode.profanity, .rateLimited, .profanityBlocked] {
            let repository = VoteTestRepository()
            repository.commentFailure = CommentFailure(code: code, message: "서버가 내려준 안내")
            let reactor = FeedCommentReactor(repository: repository, feedID: 42)
            reactor.send(.configure(context()))
            await eventually {
                !reactor.currentState.isLoading
            }
            reactor.send(.changeInput("원래 의견"))
            reactor.send(.submit)
            await eventually {
                reactor.currentState.noticeID > 0
            }
            XCTAssertEqual(reactor.currentState.notice, "서버가 내려준 안내")
            XCTAssertFalse(reactor.currentState.canSubmit)
            reactor.send(.changeInput("원래 의견"))
            XCTAssertFalse(reactor.currentState.canSubmit)
            reactor.send(.submit)
            XCTAssertEqual(repository.postedContents.count, 1)
            reactor.send(.changeInput("수정한 의견"))
            XCTAssertTrue(reactor.currentState.canSubmit)
        }
    }

    func testPaginationDeduplicatesAndUsesCursorAndCurrentSort() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1)]
        repository.nextCommentCursor = 1
        repository.hasNextComments = true
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context()))
        await eventually {
            !reactor.currentState.isLoading
        }
        repository.comments = [comment(1), comment(2)]
        repository.hasNextComments = false
        reactor.send(.loadNext)
        reactor.send(.loadNext)
        await eventually {
            !reactor.currentState.isLoadingNext
        }
        XCTAssertEqual(reactor.currentState.comments.map(\.id), [1, 2])
        XCTAssertEqual(repository.commentRequests.count, 2)
        XCTAssertEqual(repository.commentRequests.last?.cursor, 1)
        XCTAssertEqual(repository.commentRequests.last?.size, 20)
        XCTAssertFalse(reactor.currentState.hasNext)
    }

    func testSortDiscardsPreviousRequestResponse() async {
        let repository = VoteTestRepository()
        let old = comment(1)
        let newest = comment(2)
        repository.commentLoader = { _, sort in
            if sort == .registered {
                try await Task.sleep(for: .milliseconds(150))
            }
            return CommentPage(comments: [sort == .registered ? old : newest], nextCursor: nil, hasNext: false)
        }
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context()))
        reactor.send(.selectSort(.latest))
        await eventually {
            reactor.currentState.comments.first?.id == 2
        }
        try? await Task.sleep(for: .milliseconds(180))
        XCTAssertEqual(reactor.currentState.comments.map(\.id), [2])
        XCTAssertEqual(reactor.currentState.sort, .latest)
        XCTAssertFalse(reactor.currentState.isLoading)
    }

    func testOwnCommentDeletionAndOtherCommentReport() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1, mine: true), comment(2)]
        let delegate = CommentDelegateSpy()
        let reactor = FeedCommentReactor(repository: repository, feedID: 42, delegate: delegate)
        reactor.send(.configure(context()))
        await eventually {
            !reactor.currentState.isLoading
        }
        reactor.send(.requestReport(1))
        XCTAssertNil(reactor.currentState.alert)
        reactor.send(.requestDelete(2))
        XCTAssertNil(reactor.currentState.alert)
        reactor.send(.requestDelete(1))
        XCTAssertEqual(reactor.currentState.alert?.buttons.last?.role, .destructive)
        reactor.send(.confirmDelete(1))
        await eventually {
            reactor.currentState.comments.count == 1
        }
        XCTAssertEqual(repository.deletedComments, [1])
        XCTAssertEqual(reactor.currentState.count, 1)
        reactor.send(.requestReport(2))
        XCTAssertEqual(reactor.currentState.alert?.title, "이 댓글을 신고할까요?")
        reactor.send(.confirmReport(2))
        await eventually {
            reactor.currentState.comments.isEmpty
        }
        XCTAssertEqual(repository.reportedComments, [2])
        XCTAssertEqual(reactor.currentState.count, 0)
        XCTAssertEqual(delegate.feedIDs, [42, 42])
    }

    func testGuestCannotOpenOrConfirmCommentMenu() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1, mine: true), comment(2)]
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context(guest: true)))
        await eventually {
            !reactor.currentState.isLoading
        }
        reactor.send(.requestDelete(1))
        reactor.send(.confirmDelete(1))
        reactor.send(.requestReport(2))
        reactor.send(.confirmReport(2))
        XCTAssertNil(reactor.currentState.alert)
        XCTAssertTrue(repository.deletedComments.isEmpty)
        XCTAssertTrue(repository.reportedComments.isEmpty)
    }

    func testDeletedCommentErrorRemovesStaleRowAndRefreshesHome() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1, mine: true)]
        repository.commentFailure = CommentFailure(code: .notFound, message: "not found")
        let delegate = CommentDelegateSpy()
        let reactor = FeedCommentReactor(repository: repository, feedID: 42, delegate: delegate)
        reactor.send(.configure(context(count: 1)))
        await eventually {
            !reactor.currentState.isLoading
        }
        reactor.send(.confirmDelete(1))
        await eventually {
            reactor.currentState.noticeID > 0
        }
        XCTAssertTrue(reactor.currentState.comments.isEmpty)
        XCTAssertEqual(reactor.currentState.count, 0)
        XCTAssertEqual(reactor.currentState.notice, "이미 삭제된 댓글이에요.")
        XCTAssertEqual(delegate.feedIDs, [42])
    }

    func testFeedVotingUnlocksComments() async {
        let repository = VoteTestRepository()
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42))
        reactor.send(.viewDidLoad)
        await eventually {
            reactor.currentState.phase == .success
        }
        XCTAssertFalse(reactor.comments.currentState.canView)
        XCTAssertTrue(repository.commentRequests.isEmpty)
        reactor.send(.vote(0))
        await eventually {
            reactor.comments.currentState.canWrite && !reactor.comments.currentState.isLoading
        }
        XCTAssertEqual(reactor.comments.currentState.context?.selectedVoteID, 0)
        XCTAssertEqual(repository.commentRequests.count, 1)
    }

    func testCommentDesignInputDelegateAndDisabledState() throws {
        let input = BNCommentInputView()
        let delegate = CommentInputDelegateSpy()
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 393, height: 300))
        host.addSubview(input)
        input.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            input.leadingAnchor.constraint(equalTo: host.leadingAnchor), input.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            input.topAnchor.constraint(equalTo: host.topAnchor)
        ])
        input.setConfiguration(
            .init(text: "의견", profileImageURL: nil, votedOption: "사! 가즈아!", isEnabled: true, canSubmit: true, placeholder: "댓글을 남겨주세요!", delegate: delegate))
        host.layoutIfNeeded()
        let submit = try XCTUnwrap(
            descendants(input).compactMap {
                $0 as? UIButton
            }.first)
        XCTAssertEqual(submit.bounds.width, 46, accuracy: 0.1)
        XCTAssertEqual(submit.bounds.height, 42, accuracy: 0.1)
        XCTAssertTrue(submit.isEnabled)
        submit.sendActions(for: .touchUpInside)
        XCTAssertEqual(delegate.submissions, 1)
        let textView = try XCTUnwrap(
            descendants(input).compactMap {
                $0 as? UITextView
            }.first)
        textView.text = "변경"
        input.textViewDidChange(textView)
        XCTAssertEqual(delegate.changedTexts, ["변경"])
        input.setConfiguration(
            .init(text: "", profileImageURL: nil, votedOption: nil, isEnabled: false, canSubmit: false, placeholder: "로그인 후 의견을 작성할 수 있어요.", delegate: delegate)
        )
        XCTAssertFalse(textView.isEditable)
        XCTAssertFalse(submit.isEnabled)
    }

    func testCommentScreensAndKeyboardEntrySnapshots() async throws {
        BNFont.loadFonts()
        for width: CGFloat in [320, 393] {
            for mode in ["locked", "empty", "comments", "closed", "guest"] {
                let repository = VoteTestRepository()
                let authorID = mode == "locked" || mode == "closed" || mode == "guest" ? 2 : 1
                let sample = VoteTestRepository.sampleVote(authorID: authorID)
                repository.votes = [
                    Domain.Vote(
                        feedId: sample.feedId, content: sample.content, price: sample.price,
                        category: sample.category, yesCount: sample.yesCount, noCount: sample.noCount,
                        voteStatus: mode == "closed" || mode == "guest" ? .closed : .open,
                        images: [], author: sample.author, createdAt: sample.createdAt,
                        hasVoted: false, myVoteChoice: nil, link: nil, title: sample.title,
                        commentCount: mode == "comments" ? 3 : 0)
                ]
                if mode == "comments" {
                    repository.comments = [comment(1, mine: true, author: true, choice: nil), comment(2), comment(3, choice: .no)]
                }
                if mode == "guest" {
                    repository.cachedUserOverride = User(id: 99, nickname: "비회원", profileImage: "", socialAccount: "", email: "")
                }
                let reactor = FeedDetailReactor(
                    feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42, scrollToComments: true))
                let controller = FeedDetailViewController(reactor: reactor)
                let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: width == 320 ? 568 : 852))
                window.rootViewController = controller
                window.makeKeyAndVisible()
                controller.view.frame = window.bounds
                await eventually {
                    reactor.currentState.phase == .success && !reactor.comments.currentState.isLoading
                }
                try? await Task.sleep(for: .milliseconds(350))
                controller.view.layoutIfNeeded()
                let views = descendants(controller.view)
                let input = try XCTUnwrap(
                    views.compactMap {
                        $0 as? BNCommentInputView
                    }.first)
                let editor = try XCTUnwrap(
                    descendants(input).compactMap {
                        $0 as? UITextView
                    }.first)
                XCTAssertEqual(input.bounds.width, width, accuracy: 0.1)
                XCTAssertEqual(editor.isEditable, mode == "empty" || mode == "comments" || mode == "closed")
                if mode == "closed" {
                    let labels = views.compactMap { $0 as? UILabel }
                    XCTAssertTrue(labels.contains { $0.text == "댓글을 남겨주세요!" })
                    XCTAssertTrue(labels.contains { $0.text == "첫번째 댓글을 남겨보세요!" })
                    let writeButton = views.compactMap { $0 as? UIButton }.first {
                        $0.configuration?.attributedTitle.map { String($0.characters) } == "댓글 쓰기"
                    }
                    XCTAssertNotNil(writeButton)
                    XCTAssertEqual(writeButton?.isHidden, false)
                }
                XCTAssertGreaterThan(editor.bounds.height, 40)
                XCTAssertFalse(controller.view.hasAmbiguousLayout)
                let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
                let image = renderer.image { _ in
                    window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
                let attachment = XCTAttachment(image: image)
                attachment.name = "comments-\(mode)-\(Int(width))"
                attachment.lifetime = .keepAlways
                add(attachment)
                window.isHidden = true
            }
        }
    }

    func testCommentInputGrowsToFiveLinesAndThenScrolls() throws {
        BNFont.loadFonts()
        let host = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 500))
        let input = BNCommentInputView()
        host.addSubview(input)
        input.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            input.topAnchor.constraint(equalTo: host.topAnchor), input.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            input.trailingAnchor.constraint(equalTo: host.trailingAnchor)
        ])
        let text = Array(repeating: "줄바꿈 댓글", count: 8).joined(separator: "\n")
        input.setConfiguration(
            .init(text: text, profileImageURL: nil, votedOption: nil, isEnabled: true, canSubmit: true, placeholder: "댓글을 남겨주세요!", delegate: nil))
        host.layoutIfNeeded()
        host.layoutIfNeeded()
        let editor = try XCTUnwrap(
            descendants(input).compactMap {
                $0 as? UITextView
            }.first)
        XCTAssertEqual(editor.text, text)
        XCTAssertTrue(editor.isScrollEnabled)
        XCTAssertLessThanOrEqual(editor.bounds.height, BNFont.lineHeight(.b4m) * 5 + 24 + 1 / UIScreen.main.scale)
        XCTAssertGreaterThan(editor.contentSize.height, editor.bounds.height)
    }

    func testInitialCommentFocusOnlyOccursOnce() async throws {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote(authorID: 1)]
        let reactor = FeedDetailReactor(
            feedRepository: repository, userRepository: repository, commentRepository: repository,
            argument: .init(feedID: 42, scrollToComments: true, focusCommentInput: true))
        let controller = FeedDetailViewController(reactor: reactor)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        await eventually {
            reactor.comments.currentState.canWrite
        }
        let editor = try XCTUnwrap(
            descendants(controller.view).compactMap {
                $0 as? UITextView
            }.first)
        await eventually {
            editor.isFirstResponder
        }
        editor.resignFirstResponder()
        reactor.comments.send(.changeInput("수정"))
        try? await Task.sleep(for: .milliseconds(50))
        XCTAssertFalse(editor.isFirstResponder)
        window.isHidden = true
    }

    func testHomeCommentPreviewTapAndRefresh() async throws {
        let repository = VoteTestRepository()
        let preview = CommentPreview(authorType: .member, nickname: "댓글 사용자", profileImage: nil, content: "최신 댓글 미리보기", isAuthor: false, voteChoice: .yes)
        repository.votes = [VoteTestRepository.sampleVote(commentCount: 120, latestComment: preview)]
        let reactor = HomeReactor(
            feedRepository: repository, notificationStore: VoteTestNotificationStore(), userRepository: repository, reportFeedRepository: repository,
            analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
        let controller = HomeViewController(reactor: reactor)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        try? await Task.sleep(for: .milliseconds(100))
        controller.view.layoutIfNeeded()
        let card = try XCTUnwrap(
            descendants(controller.view).compactMap {
                $0 as? BNFeedCommentPreviewView
            }.first)
        XCTAssertEqual(card.bounds.height, 48, accuracy: 1 / window.screen.scale)
        XCTAssertEqual(card.convert(card.bounds, to: controller.view).minX, 62, accuracy: 0.1)
        XCTAssertTrue(
            descendants(controller.view).compactMap {
                $0 as? UILabel
            }.contains {
                $0.text == "99+"
            })
        card.sendActions(for: .touchUpInside)
        XCTAssertEqual(repository.commentDestinations.last?.id, 42)
        XCTAssertEqual(repository.commentDestinations.last?.focusInput, false)
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let attachment = XCTAttachment(image: image)
        attachment.name = "home-comment-preview-393"
        attachment.lifetime = .keepAlways
        add(attachment)
        repository.votes = [VoteTestRepository.sampleVote(commentCount: 0)]
        reactor.send(.refreshComments(42))
        await eventually {
            reactor.currentState.feeds.first?.commentCount == 0
        }
        XCTAssertNil(reactor.currentState.feeds.first?.latestComment)
        XCTAssertEqual(reactor.currentState.feeds.first?.voteOptions.map(\.voteCount), [10, 5])
        window.isHidden = true
    }

    func testHomeVoteSnackbarActionOpensCommentInput() async throws {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote()]
        let reactor = HomeReactor(
            feedRepository: repository, notificationStore: VoteTestNotificationStore(), userRepository: repository, reportFeedRepository: repository,
            analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
        let controller = HomeViewController(reactor: reactor)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        await eventually {
            reactor.currentState.feedPhase == .success
        }
        reactor.send(.vote("42", 0))
        await eventually {
            reactor.currentState.snackBarEvent.id > 0
        }
        try? await Task.sleep(for: .milliseconds(50))
        let action = try XCTUnwrap(
            descendants(controller.view).compactMap {
                $0 as? UIButton
            }.first {
                $0.attributedTitle(for: .normal)?.string == "의견 남기기"
            })
        action.sendActions(for: .touchUpInside)
        XCTAssertEqual(repository.commentDestinations.last?.id, 42)
        XCTAssertEqual(repository.commentDestinations.last?.focusInput, true)
        window.isHidden = true
    }

    private func descendants(_ view: UIView) -> [UIView] {
        view.subviews.flatMap {
            [$0] + descendants($0)
        }
    }
}

@MainActor
private final class CommentDelegateSpy: FeedCommentDelegate {
    var feedIDs: [Int] = []
    func commentsDidChange(feedID: Int) {
        feedIDs.append(feedID)
    }
}

private final class CommentInputDelegateSpy: BNCommentInputViewDelegate {
    var submissions = 0
    var changedTexts: [String] = []
    func commentInputView(_ view: BNCommentInputView, didChange text: String) {
        changedTexts.append(text)
    }
    func commentInputViewDidSubmit(_ view: BNCommentInputView) {
        submissions += 1
    }
}

extension FeedCommentTests {
    func testCommentLikesUseServerStateAndRejectRepliesAndGuests() async {
        let repository = VoteTestRepository()
        let root = comment(1)
        let reactor = FeedCommentReactor(repository: repository, feedID: 42, parentID: 1, rootComment: root)
        reactor.send(.configure(context()))
        await eventually { !reactor.currentState.isLoading }
        reactor.send(.toggleLike(1))
        await eventually { reactor.currentState.rootComment?.isLiked == true }
        XCTAssertEqual(reactor.currentState.rootComment?.likeCount, 1)
        reactor.send(.toggleLike(1))
        await eventually { reactor.currentState.rootComment?.isLiked == false }
        XCTAssertEqual(repository.likeRequests.map(\.isLiked), [true, false])
        reactor.send(.toggleLike(2))
        XCTAssertEqual(repository.likeRequests.count, 2)
        reactor.send(.configure(context(guest: true)))
        reactor.send(.toggleLike(1))
        XCTAssertEqual(repository.likeRequests.count, 2)
    }

    func testLikeFailureRetainsCountAndClearsPendingState() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1)]
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context()))
        await eventually { !reactor.currentState.isLoading }
        repository.shouldFail = true
        reactor.send(.toggleLike(1))
        await eventually { reactor.currentState.notice != nil }
        XCTAssertFalse(reactor.currentState.comments[0].isLiked)
        XCTAssertEqual(reactor.currentState.comments[0].likeCount, 0)
        XCTAssertTrue(reactor.currentState.updatingLikeIDs.isEmpty)
    }

    func testReplyDesignAtNarrowAndRegularWidths() async throws {
        BNFont.loadFonts()
        for width: CGFloat in [320, 375] {
            let repository = VoteTestRepository()
            let root = comment(1, replyCount: 1).updatingLike(.init(likeCount: 120, isLiked: true))
            repository.comments = [comment(2, choice: nil)]
            let reactor = FeedCommentReactor(repository: repository, feedID: 42, parentID: 1, rootComment: root)
            let controller = CommentRepliesViewController(reactor: reactor, root: root, context: context())
            let navigation = UINavigationController(rootViewController: UIViewController())
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 812))
            window.rootViewController = navigation
            window.makeKeyAndVisible()
            navigation.pushViewController(controller, animated: false)
            await eventually { !reactor.currentState.isLoading && reactor.currentState.context != nil }
            controller.view.layoutIfNeeded()
            let table = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? UITableView }.first)
            await eventually {
                table.layoutIfNeeded()
                return table.numberOfRows(inSection: 0) == 1 && table.cellForRow(at: IndexPath(row: 0, section: 0)) != nil
            }
            XCTAssertEqual(table.backgroundColor, ColorPalette.gray0)
            XCTAssertEqual(table.cellForRow(at: IndexPath(row: 0, section: 0))?.backgroundColor, ColorPalette.gray0)
            let input = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? BNCommentInputView }.first)
            let label = try XCTUnwrap(descendants(input).compactMap { $0 as? UILabel }.first { $0.text == "‘댓글 사용자’ 님에게 답글 남기는 중" })
            XCTAssertEqual(label.font.pointSize, 12)
            XCTAssertEqual(label.center.x, input.bounds.midX, accuracy: 1)
            let bar = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? BNNavigationBar }.first)
            XCTAssertEqual(bar.bounds.height, 60, accuracy: 1)
            let back = try XCTUnwrap(descendants(bar).compactMap { $0 as? UIButton }.first)
            XCTAssertEqual(back.accessibilityLabel, "뒤로가기")
            XCTAssertNotNil(back.image(for: .normal))
            XCTAssertEqual(back.bounds.size, CGSize(width: 40, height: 40))
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            let attachment = XCTAttachment(image: image)
            attachment.name = "reply-design-\(Int(width))"
            attachment.lifetime = .keepAlways
            add(attachment)
            try image.pngData()?.write(to: URL(fileURLWithPath: "/private/tmp/BuyOrNotReplyDesign-\(Int(width)).png"))
            back.sendActions(for: .touchUpInside)
            await eventually { navigation.viewControllers.count == 1 }
            window.isHidden = true
        }
    }
}

extension FeedCommentTests {
    func testCommentActionsAlignWithBodyAndPreserveCountStates() throws {
        BNFont.loadFonts()
        let item = BNCommentItemView()
        item.backgroundColor = ColorPalette.gray0
        let delegate = CommentItemDelegateSpy()
        item.setConfiguration(.init(id: 42, nickname: "거북이날다12456", profileImageURL: nil, time: "2시간 전", content: "이거 저 사봤는데 겁나 무겁고.. 그냥 그래요..", tag: nil, bubble: nil, showsMenu: true,
            actions: .init(replyCount: 0, likeCount: 0, isLiked: false, isLikeEnabled: true), delegate: delegate))
        let size = item.systemLayoutSizeFitting(CGSize(width: 335, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
        item.frame = CGRect(origin: .zero, size: size)
        item.layoutIfNeeded()
        let reply = try XCTUnwrap(descendants(item).compactMap { $0 as? UIButton }.first { $0.accessibilityIdentifier == "comment.reply" })
        let like = try XCTUnwrap(descendants(item).compactMap { $0 as? UIButton }.first { $0.accessibilityIdentifier == "comment.like" })
        XCTAssertEqual(reply.convert(reply.bounds, to: item).minX, 44, accuracy: 0.5)
        XCTAssertEqual(reply.configuration?.image?.size.width, 13)
        XCTAssertEqual((reply.titleLabel?.attributedText?.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)?.pointSize, 12)
        reply.sendActions(for: .touchUpInside)
        like.sendActions(for: .touchUpInside)
        XCTAssertEqual(delegate.replyIDs, [42])
        XCTAssertEqual(delegate.likeIDs, [42])
        let image = UIGraphicsImageRenderer(bounds: item.bounds).image { item.layer.render(in: $0.cgContext) }
        try image.pngData()?.write(to: URL(fileURLWithPath: "/private/tmp/BuyOrNotCommentActions.png"))
        item.setConfiguration(.init(id: 42, nickname: "작성자", profileImageURL: nil, time: "방금 전", content: "의견", tag: nil, bubble: nil, showsMenu: false,
            actions: .init(replyCount: 120, likeCount: 120, isLiked: true, isLikeEnabled: true), delegate: delegate))
        XCTAssertEqual(like.configuration?.attributedTitle.map { String($0.characters) }, "99+")
        XCTAssertEqual(reply.configuration?.attributedTitle.map { String($0.characters) }, "99+")
        XCTAssertEqual(like.accessibilityValue, "공감함")
    }
}

private final class CommentItemDelegateSpy: BNCommentItemViewDelegate {
    var replyIDs: [Int] = []
    var likeIDs: [Int] = []
    func commentItemView(_ view: BNCommentItemView, didTapMenuFor commentID: Int, anchor: UIView) {}
    func commentItemView(_ view: BNCommentItemView, didTapReplyFor commentID: Int) { replyIDs.append(commentID) }
    func commentItemView(_ view: BNCommentItemView, didTapLikeFor commentID: Int) { likeIDs.append(commentID) }
}

extension FeedCommentTests {
    func testReturningFromRepliesRefreshesFeedAndUnchangedCommentIDs() async {
        let repository = VoteTestRepository()
        let initial = VoteTestRepository.sampleVote(authorID: 1, commentCount: 2)
        repository.votes = [initial]
        repository.comments = [comment(1, replies: [comment(2, choice: nil)])]
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository,
            commentRepository: repository, argument: .init(feedID: 42))
        reactor.send(.viewDidLoad)
        await eventually { reactor.currentState.phase == .success && reactor.comments.currentState.comments.count == 1 }
        let before = repository.commentRequests.count
        repository.votes = [Domain.Vote(feedId: 42, content: "게시글 내용도 변경됨", price: initial.price,
            category: initial.category, yesCount: 100, noCount: 30, voteStatus: .closed,
            images: [], author: initial.author, createdAt: initial.createdAt, hasVoted: true, myVoteChoice: .no,
            link: initial.link, title: "갱신된 제목", commentCount: 3)]
        repository.comments = [comment(1, replies: [comment(2, choice: nil, content: "같은 ID의 수정된 답글"), comment(3, choice: nil)], content: "같은 ID의 수정된 댓글")]
        reactor.send(.refreshAfterReplies)
        await eventually { reactor.currentState.feed?.title == "갱신된 제목" && reactor.comments.currentState.comments.first?.replies.count == 2 }
        XCTAssertEqual(repository.detailRequests, [42, 42])
        XCTAssertEqual(repository.commentRequests.count, before + 1)
        XCTAssertEqual(reactor.currentState.feed?.voteOptions.map(\.voteCount), [100, 30])
        XCTAssertEqual(reactor.currentState.feed?.selectedVoteId, 1)
        XCTAssertEqual(reactor.currentState.feed?.isPeriodDone, true)
        XCTAssertEqual(reactor.comments.currentState.count, 3)
        XCTAssertEqual(reactor.comments.currentState.comments.first?.content, "같은 ID의 수정된 댓글")
        XCTAssertEqual(reactor.comments.currentState.comments.first?.replies.first?.content, "같은 ID의 수정된 답글")
    }

    func testFailedReturnRefreshKeepsFeedAndStillReloadsComments() async {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote(authorID: 1)]
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository,
            commentRepository: repository, argument: .init(feedID: 42))
        reactor.send(.viewDidLoad)
        await eventually { reactor.currentState.phase == .success && !reactor.comments.currentState.isLoading }
        repository.shouldFail = true
        repository.commentLoader = { [self] _, _ in CommentPage(comments: [comment(1)], nextCursor: nil, hasNext: false) }
        reactor.send(.refreshAfterReplies)
        await eventually { reactor.currentState.snackBarEvent.id > 0 && reactor.comments.currentState.comments.count == 1 }
        XCTAssertNotNil(reactor.currentState.feed)
        XCTAssertEqual(reactor.currentState.phase, .success)
    }

    func testNestedReplyDeletionUpdatesOnlyItsParentThread() async {
        let repository = VoteTestRepository()
        repository.comments = [comment(1, replies: [comment(2, mine: true, choice: nil), comment(3, choice: nil)])]
        let reactor = FeedCommentReactor(repository: repository, feedID: 42)
        reactor.send(.configure(context(count: 3)))
        await eventually { reactor.currentState.comments.count == 1 }
        reactor.send(.confirmDelete(2))
        await eventually { reactor.currentState.comments.first?.replies.count == 1 }
        XCTAssertEqual(repository.deletedComments, [2])
        XCTAssertEqual(reactor.currentState.comments.first?.replies.first?.id, 3)
        XCTAssertEqual(reactor.currentState.comments.first?.replyCount, 1)
        XCTAssertEqual(reactor.currentState.count, 2)
    }

    func testInlineReplyLayoutAndSnapshots() async throws {
        BNFont.loadFonts()
        for width: CGFloat in [320, 375] {
            let root = comment(1, replies: [comment(2, choice: nil, content: "답글 첫 줄\n답글 둘째 줄"), comment(3, choice: nil)])
            let repository = VoteTestRepository()
            repository.votes = [VoteTestRepository.sampleVote(authorID: 1, commentCount: 3)]
            repository.comments = [root]
            let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository,
                commentRepository: repository, argument: .init(feedID: 42, scrollToComments: true))
            let controller = FeedDetailViewController(reactor: reactor)
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 812))
            window.rootViewController = controller
            window.makeKeyAndVisible()
            await eventually { reactor.currentState.phase == .success && !reactor.comments.currentState.comments.isEmpty }
            await eventually {
                controller.view.layoutIfNeeded()
                return descendants(controller.view).contains { $0 is BNCommentThreadView }
            }
            let thread = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? BNCommentThreadView }.first)
            thread.layoutIfNeeded()
            let connection = try XCTUnwrap(thread.layer.sublayers?.compactMap { $0 as? CAShapeLayer }.first)
            XCTAssertEqual(connection.path?.boundingBox.maxX ?? 0, 44, accuracy: 0.5)
            let avatars = descendants(thread).compactMap { $0 as? BNCommentAvatarView }
            XCTAssertEqual(avatars.map { $0.bounds.width }, [32, 24, 24])
            let labels = descendants(thread).compactMap { $0 as? UILabel }
            let reply = try XCTUnwrap(labels.first { $0.text == "답글 첫 줄\n답글 둘째 줄" })
            XCTAssertEqual(reply.convert(reply.bounds, to: thread).minX, 76, accuracy: 0.5)
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in window.drawHierarchy(in: window.bounds, afterScreenUpdates: true) }
            try image.pngData()?.write(to: URL(fileURLWithPath: "/private/tmp/BuyOrNotInlineReplies-\(Int(width)).png"))
            window.isHidden = true
        }
    }
}

extension FeedCommentTests {
    func testPoppingReplyPageRefreshesVisibleDetailsWithSameCommentIDs() async throws {
        let repository = VoteTestRepository()
        repository.votes = [VoteTestRepository.sampleVote(authorID: 1, commentCount: 2)]
        repository.comments = [comment(1, replies: [comment(2, choice: nil)])]
        let reactor = FeedDetailReactor(feedRepository: repository, userRepository: repository,
            commentRepository: repository, argument: .init(feedID: 42, scrollToComments: true))
        let controller = FeedDetailViewController(reactor: reactor)
        let navigation = UINavigationController(rootViewController: controller)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 375, height: 812))
        window.rootViewController = navigation
        window.makeKeyAndVisible()
        await eventually {
            controller.view.layoutIfNeeded()
            return descendants(controller.view).contains { $0 is BNCommentThreadView }
        }
        let item = try XCTUnwrap(descendants(controller.view).compactMap { $0 as? BNCommentItemView }.first)
        controller.commentItemView(item, didTapReplyFor: 1)
        await eventually { navigation.viewControllers.count == 2 && navigation.transitionCoordinator == nil }
        repository.comments = [comment(1, replies: [comment(2, choice: nil, content: "돌아온 뒤 갱신된 답글")], content: "돌아온 뒤 갱신된 원댓글")]
        navigation.popViewController(animated: false)
        await eventually {
            controller.view.layoutIfNeeded()
            let texts = descendants(controller.view).compactMap { ($0 as? UILabel)?.text }
            return texts.contains("돌아온 뒤 갱신된 답글") && texts.contains("돌아온 뒤 갱신된 원댓글")
        }
        XCTAssertEqual(repository.detailRequests, [42, 42])
        window.isHidden = true
    }
}

extension FeedCommentTests {
    func testAuthorProfileRetainsSizeAcrossDetailAndPreviewTransitions() throws {
        BNFont.loadFonts()
        let preview = CommentPreview(authorType: .member, nickname: "댓글 작성자", profileImage: nil,
            content: "댓글 내용", isAuthor: false, voteChoice: nil)
        let image = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32)).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
        }
        for width: CGFloat in [320, 375] {
            let feed = VoteFeedView()
            let controller = UIViewController()
            controller.view.backgroundColor = ColorPalette.gray0
            let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 812))
            window.rootViewController = controller
            window.makeKeyAndVisible()
            controller.view.addSubview(feed)
            feed.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                feed.topAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.topAnchor),
                feed.leadingAnchor.constraint(equalTo: controller.view.leadingAnchor),
                feed.trailingAnchor.constraint(equalTo: controller.view.trailingAnchor)
            ])
            // Reuse the same view through home preview appearance/disappearance,
            // detail entry, and a return to home.
            let configurations: [(threaded: Bool, preview: Bool, showsPreview: Bool)] = [
                (true, true, true), (true, false, true), (true, true, false),
                (false, true, false), (false, false, false), (true, true, true)
            ]
            for configuration in configurations {
                let data = VoteFeedData(id: "42", userName: "작성자", userProfileImageURL: "", category: "기타", timeAgo: "방금 전",
                    content: "프로필 표시 검증", productImageURLs: [], price: "100", voteOptions: [],
                    latestComment: configuration.preview ? preview : nil)
                feed.setConfiguration(.init(data: data, useThreadLayout: configuration.threaded,
                    showsCommentPreview: configuration.showsPreview, delegate: nil))
                controller.view.layoutIfNeeded()
                let profile = try XCTUnwrap(descendants(feed).compactMap { $0 as? UIImageView }.first {
                    $0.accessibilityIdentifier == "feed.authorAvatar"
                })
                profile.image = image
                controller.view.layoutIfNeeded()
                XCTAssertEqual(profile.bounds.size, CGSize(width: 32, height: 32))
                XCTAssertEqual(profile.convert(profile.bounds, to: feed).minX, 20, accuracy: 0.1)
                XCTAssertFalse(profile.isHidden)
                XCTAssertTrue(profile.image === image)
                if !configuration.threaded && !configuration.preview {
                    let screenshot = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                    }
                    try screenshot.pngData()?.write(to: URL(fileURLWithPath: "/private/tmp/BuyOrNotProfileFixed-\(Int(width)).png"))
                    let attachment = XCTAttachment(image: screenshot)
                    attachment.name = "detail-profile-\(Int(width))"
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
            window.isHidden = true
        }
    }

    func testMissingProfileURLShowsFallbackWithoutIndefiniteLoading() throws {
        for value in ["", "  ", "invalid-profile-path", "ftp://example.test/profile.png"] {
            let feed = VoteFeedView()
            let data = VoteFeedData(id: "42", userName: "작성자", userProfileImageURL: value,
                category: "기타", timeAgo: "방금 전", content: "내용", productImageURLs: [], price: "100", voteOptions: [])
            feed.setConfiguration(.init(data: data, useThreadLayout: false, showsCommentPreview: false, delegate: nil))
            let profile = try XCTUnwrap(descendants(feed).compactMap { $0 as? UIImageView }.first {
                $0.accessibilityIdentifier == "feed.authorAvatar"
            })
            let spinner = try XCTUnwrap(profile.subviews.compactMap { $0 as? UIActivityIndicatorView }.first)
            XCTAssertFalse(spinner.isAnimating)
            XCTAssertTrue(spinner.isHidden)
            XCTAssertEqual(profile.backgroundColor, ColorPalette.gray100)
        }
    }
}
