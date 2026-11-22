//
//  FeedDetailReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor
import DesignSystem
import Domain

public final class FeedDetailReactor: BaseReactor<FeedDetailAction, FeedDetailMutation, FeedDetailState> {
    private let feedRepository: FeedRepository
    private let userRepository: UserRepository
    private let feedID: Int
    private var mapper: VoteFeedMapper
    public let comments: FeedCommentReactor
    public let argument: Argument
    private var subscriptions = Set<AnyCancellable>()
    private var pendingVoteOptionID: Int?
    private var refreshGeneration = 0

    public init(feedRepository: FeedRepository, userRepository: UserRepository, commentRepository: CommentRepository, argument: Argument) {
        self.argument = argument
        comments = FeedCommentReactor(repository: commentRepository, feedID: argument.feedID, delegate: argument.delegate)
        self.feedRepository = feedRepository
        self.userRepository = userRepository
        feedID = argument.feedID
        mapper = VoteFeedMapper(currentUserId: userRepository.getCachedUser()?.id)
        super.init(initialState: FeedDetailState())
        state.compactMap(\.feed).sink { [weak self] feed in
            guard let self else { return }
            let context = commentContext(for: feed)
            comments.send(.configure(context))
        }.store(in: &subscriptions)
    }

    private func commentContext(for feed: VoteFeedData) -> FeedCommentContext {
        let user = userRepository.getCachedUser()
        return FeedCommentContext(isOwner: feed.isMine, isGuest: user?.socialAccount == nil,
            hasVoted: feed.hasVoted, isClosed: feed.isPeriodDone, selectedVoteID: feed.hasVoted ? feed.selectedVoteId : nil,
            profileImageURL: user?.profileImage, count: feed.commentCount)
    }

    public override func mutate(action: FeedDetailAction) -> AnyPublisher<FeedDetailMutation, Never> {
        if case .didTapLeadingButton = action {
            return Just(.dismiss).eraseToAnyPublisher()
        }
        if case .didCopyShareLink = action {
            return Just(.snackBar(BNSnackBarItem(text: "링크를 복사했어요."))).eraseToAnyPublisher()
        }
        if case .refreshAfterReplies = action { refreshGeneration += 1 }
        let requestGeneration = refreshGeneration
        let feed = currentState.feed
        if case .vote(let optionID) = action {
            guard let feed, feed.canVote, pendingVoteOptionID == nil, feed.voteOptions.contains(where: { $0.id == optionID }) else {
                return Empty().eraseToAnyPublisher()
            }
        }
        let effect: AnyPublisher<FeedDetailMutation, Never> = VoteEffect.run { [weak self] in
            guard let self else {
                return []
            }
            do {
                switch action {
                case .refreshAfterReplies:
                    let vote = try await feedRepository.getFeedDetail(feedId: feedID)
                    guard requestGeneration == refreshGeneration else { return [] }
                    let refreshed = mapper.make(vote)
                    comments.send(.configure(commentContext(for: refreshed), forceReload: true))
                    return [.setFeed(refreshed)]
                case .viewDidLoad:
                    if let user = try? await userRepository.getMe() {
                        userRepository.cacheUser(user)
                        mapper = VoteFeedMapper(currentUserId: user.id)
                    }
                    let vote = try await feedRepository.getFeedDetail(feedId: feedID)
                    return [.setFeed(mapper.make(vote)), .setPhase(.success)]
                case .vote(let optionID):
                    guard [0, 1].contains(optionID) else {
                        return []
                    }
                    let result = try await feedRepository.voteFeed(feedId: feedID, choice: optionID == 0 ? .yes : .no)
                    argument.voteDelegate?.didVote(result: result, optionID: optionID)
                    return [.applyVote(result, optionID)]
                case .deleteFeed:
                    try await feedRepository.deleteVoteFeed(feedId: feedID)
                    return [.setFeed(nil), .dismiss]
                case .reportFeed:
                    try await feedRepository.reportVoteFeed(feedId: feedID)
                    return [.setFeed(nil), .snackBar(BNSnackBarItem(text: "신고가 완료되었습니다.", icon: .completed, color: ColorPalette.red100))]
                case .blockUser:
                    guard let feed else {
                        return []
                    }
                    try await userRepository.blockUser(userId: feed.userId)
                    return [.setFeed(nil), .snackBar(BNSnackBarItem(text: "\(feed.userName)님이 차단되었어요."))]
                case .didTapLeadingButton, .didCopyShareLink: return []
                }
            } catch {
                if case .refreshAfterReplies = action {
                    guard requestGeneration == refreshGeneration else { return [] }
                    comments.send(.reload)
                    return [.snackBar(BNSnackBarItem(text: "게시글을 새로 불러오지 못했어요. 다시 시도해 주세요."))]
                }
                if case .viewDidLoad = action {
                    return [.setPhase(.error)]
                }
                if case .vote = action, let feed {
                    return [.voteFailed(feed), .snackBar(BNSnackBarItem(text: "투표하지 못했어요. 다시 시도해 주세요."))]
                }
                // 기존 상세 화면은 삭제 요청 실패 시에도 화면을 닫습니다.
                if case .deleteFeed = action {
                    return [.dismiss]
                }
                return []
            }
        }
        if case .viewDidLoad = action {
            return effect.prepend(.setPhase(.loading)).eraseToAnyPublisher()
        }
        if case .vote(let optionID) = action {
            return effect.prepend(.beginVote(optionID, userRepository.getCachedUser()?.profileImage)).eraseToAnyPublisher()
        }
        return effect
    }

    public override func reduce(state: FeedDetailState, mutation: FeedDetailMutation) -> FeedDetailState {
        var state = state
        switch mutation {
        case .setPhase(let phase): state.phase = phase
        case .setFeed(let feed):
            if let feed, let optionID = pendingVoteOptionID, feed.canVote {
                state.feed = feed.beginningVote(optionID: optionID, profileImageURL: userRepository.getCachedUser()?.profileImage)
            } else { state.feed = feed }
        case .beginVote(let optionID, let profileImageURL):
            pendingVoteOptionID = optionID
            state.feed = state.feed?.beginningVote(optionID: optionID, profileImageURL: profileImageURL)
        case .voteFailed(let original):
            pendingVoteOptionID = nil
            if state.feed?.isSubmittingVote == true { state.feed = state.feed?.restoringVote(from: original) }
        case .applyVote(let result, let id):
            let wasPending = pendingVoteOptionID != nil
            pendingVoteOptionID = nil
            if let feed = state.feed {
                state.feed = mapper.applying(result, to: feed, selectedOptionId: id, hadExistingVote: wasPending ? false : nil)
            }
        case .snackBar(let item):
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        case .dismiss: state.dismissEventID += 1
        }
        return state
    }
}
