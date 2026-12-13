//
//  FeedCommentReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Combine
import CombineReactor
import Core
import Domain
import Foundation

public final class FeedCommentReactor: BaseReactor<FeedCommentAction, FeedCommentMutation, FeedCommentState> {
    private let repository: CommentRepository
    private let feedID: Int
    private let parentID: Int?
    private weak var delegate: FeedCommentDelegate?
    private var generation = 0
    private let pageSize = 20

    public init(repository: CommentRepository, feedID: Int, parentID: Int? = nil, rootComment: Comment? = nil, delegate: FeedCommentDelegate? = nil) {
        self.repository = repository
        self.feedID = feedID
        self.parentID = parentID
        self.delegate = delegate
        var state = FeedCommentState()
        state.rootComment = rootComment
        super.init(initialState: state)
    }

    func replyReactor(parent: Comment) -> FeedCommentReactor {
        FeedCommentReactor(repository: repository, feedID: feedID, parentID: parent.id, rootComment: parent, delegate: delegate)
    }

    public func setDelegate(_ delegate: FeedCommentDelegate?) {
        self.delegate = delegate
    }

    public override func mutate(action: FeedCommentAction) -> AnyPublisher<FeedCommentMutation, Never> {
        switch action {
        case .configure(let context, let forceReload):
            guard forceReload || context != currentState.context else {
                return Empty().eraseToAnyPublisher()
            }
            if context.canView {
                return load(sort: currentState.sort).prepend(.context(context)).eraseToAnyPublisher()
            }
            generation += 1
            return Just(.context(context)).eraseToAnyPublisher()
        case .changeInput(let input):
            return Just(.input(Self.limitInput(input))).eraseToAnyPublisher()
        case .selectSort(let sort):
            guard currentState.canView, sort != currentState.sort else {
                return Empty().eraseToAnyPublisher()
            }
            return load(sort: sort).prepend(.sort(sort)).eraseToAnyPublisher()
        case .reload:
            guard currentState.canView else {
                return Empty().eraseToAnyPublisher()
            }
            return load(sort: currentState.sort)
        case .loadNext:
            guard currentState.canView, currentState.hasNext, !currentState.isLoading, !currentState.isLoadingNext else {
                return Empty().eraseToAnyPublisher()
            }
            return load(sort: currentState.sort, cursor: currentState.nextCursor, append: true)
        case .toggleLike(let id):
            guard currentState.context?.isGuest == false, currentState.canView,
                  !currentState.updatingLikeIDs.contains(id),
                  let comment = (parentID == nil ? currentState.comments.first { $0.id == id } : currentState.rootComment),
                  comment.id == id else { return Empty().eraseToAnyPublisher() }
            return VoteEffect.run { [weak self] () -> [FeedCommentMutation] in
                guard let self else { return [] }
                do {
                    let result = try await repository.setCommentLike(feedId: feedID, commentId: id, isLiked: !comment.isLiked)
                    delegate?.commentsDidChange(feedID: feedID)
                    return [.finishLike(id, result)]
                } catch {
                    return [.finishLike(id, nil), .notice("공감을 반영하지 못했어요. 다시 시도해 주세요.")]
                }
            }.prepend(.beginLike(id)).eraseToAnyPublisher()
        case .submit:
            guard currentState.canSubmit else {
                return Empty().eraseToAnyPublisher()
            }
            let content = currentState.input.trimmingCharacters(in: .whitespacesAndNewlines)
            return VoteEffect.run { [weak self] () -> [FeedCommentMutation] in
                guard let self else {
                    return []
                }
                do {
                    if let parentID {
                        _ = try await repository.postReply(feedId: feedID, commentId: parentID, content: content)
                    } else {
                        _ = try await repository.postComment(feedId: feedID, content: content)
                    }
                    delegate?.commentsDidChange(feedID: feedID)
                    return [.posted, .notice("의견을 남겼어요!")]
                } catch {
                    let failure = error as? CommentFailure
                    return [
                        .submitFailed(blocked: failure?.code.blocksUnchangedSubmission == true),
                        .notice(Self.createMessage(failure))
                    ]
                }
            }.prepend(.beginSubmit)
                .flatMap { [weak self] mutation -> AnyPublisher<FeedCommentMutation, Never> in
                    guard let self else {
                        return Empty().eraseToAnyPublisher()
                    }
                    if case .posted = mutation {
                        return load(sort: .latest).prepend(mutation).eraseToAnyPublisher()
                    }
                    return Just(mutation).eraseToAnyPublisher()
                }.eraseToAnyPublisher()
        case .requestDelete(let id), .requestReport(let id):
            guard currentState.context?.isGuest == false,
                let comment = currentState.comment(id: id)
            else {
                return Empty().eraseToAnyPublisher()
            }
            let deleting: Bool
            if case .requestDelete = action {
                deleting = true
            } else {
                deleting = false
            }
            guard deleting == comment.isMine else {
                return Empty().eraseToAnyPublisher()
            }
            return Just(
                .alert(
                    AlertConfig(
                        title: deleting ? "정말 삭제하시겠어요?" : "이 댓글을 신고할까요?",
                        message: deleting ? "삭제한 댓글은 복구할 수 없어요." : "신고한 내용은 운영 정책에 따라 검토돼요.",
                        buttons: [
                            .cancel,
                            .init(
                                text: deleting ? "삭제" : "신고하기", role: deleting ? .destructive : .primary,
                                action: deleting ? .confirmDelete(id) : .confirmReport(id))
                        ]
                    ))
            ).eraseToAnyPublisher()
        case .confirmDelete(let id), .confirmReport(let id):
            guard currentState.context?.isGuest == false,
                let comment = currentState.comment(id: id)
            else {
                return Just(.alert(nil)).eraseToAnyPublisher()
            }
            let deleting: Bool
            if case .confirmDelete = action {
                deleting = true
            } else {
                deleting = false
            }
            guard deleting == comment.isMine else {
                return Just(.alert(nil)).eraseToAnyPublisher()
            }
            return VoteEffect.run { [weak self] () -> [FeedCommentMutation] in
                guard let self else {
                    return []
                }
                do {
                    if deleting {
                        try await repository.deleteComment(feedId: feedID, commentId: id)
                    } else {
                        try await repository.reportComment(feedId: feedID, commentId: id)
                    }
                    delegate?.commentsDidChange(feedID: feedID)
                    return [.remove(id), .notice(deleting ? "삭제가 완료되었어요." : "댓글 신고가 접수되었어요.")]
                } catch {
                    let failure = error as? CommentFailure
                    var mutations: [FeedCommentMutation] = []
                    if failure?.code == .notFound {
                        mutations.append(.remove(id))
                        delegate?.commentsDidChange(feedID: feedID)
                    }
                    mutations.append(.notice(Self.actionMessage(failure, deleting: deleting)))
                    return mutations
                }
            }.prepend(.alert(nil)).eraseToAnyPublisher()
        case .dismissAlert:
            return Just(.alert(nil)).eraseToAnyPublisher()
        }
    }

    public override func reduce(state: FeedCommentState, mutation: FeedCommentMutation) -> FeedCommentState {
        var state = state
        switch mutation {
        case .beginLike(let id): state.updatingLikeIDs.insert(id)
        case .finishLike(let id, let result):
            state.updatingLikeIDs.remove(id)
            if let result {
                state.comments = state.comments.map { $0.id == id ? $0.updatingLike(result) : $0 }
                if state.rootComment?.id == id { state.rootComment = state.rootComment?.updatingLike(result) }
            }
        case .context(let context):
            state.context = context
            state.count = context.count
            if !context.canView {
                state.comments = []
                state.isLoading = false
                state.isLoadingNext = false
                state.hasNext = false
                state.nextCursor = nil
            }
        case .input(let input):
            if input != state.input {
                state.isSubmitBlocked = false
            }
            state.input = input
        case .sort(let sort): state.sort = sort
        case .beginLoad:
            state.isLoading = true
            state.isLoadingNext = false
        case .beginNext: state.isLoadingNext = true
        case .page(let page, let append):
            var ids = Set<Int>()
            state.comments = (append ? state.comments + page.comments : page.comments).filter {
                ids.insert($0.id).inserted
            }
            state.nextCursor = page.nextCursor
            state.hasNext = page.hasNext
            state.isLoading = false
            state.isLoadingNext = false
        case .loadFailed(let next):
            if next {
                state.isLoadingNext = false
            } else {
                state.isLoading = false
            }
        case .beginSubmit: state.isSubmitting = true
        case .posted:
            state.isSubmitting = false
            state.isSubmitBlocked = false
            state.input = ""
            state.sort = .latest
            state.count += 1
        case .submitFailed(let blocked):
            state.isSubmitting = false
            state.isSubmitBlocked = blocked
        case .remove(let id):
            if let root = state.comments.first(where: { $0.id == id }) {
                state.comments.removeAll { $0.id == id }
                state.count = max(state.count - 1 - root.replyCount, 0)
            } else if state.comment(id: id) != nil {
                state.comments = state.comments.map { $0.removingReply(id: id) }
                state.count = max(state.count - 1, 0)
            }
        case .alert(let alert): state.alert = alert
        case .notice(let text):
            state.noticeID += 1
            state.notice = text
        }
        return state
    }

    private func load(sort: CommentSort, cursor: Int? = nil, append: Bool = false) -> AnyPublisher<FeedCommentMutation, Never> {
        if !append {
            generation += 1
        }
        let requestGeneration = generation
        return VoteEffect.run { [weak self] () -> [FeedCommentMutation] in
            guard let self else {
                return []
            }
            do {
                let page: CommentPage
                if let parentID {
                    var result = try await repository.getReplies(feedId: feedID, commentId: parentID, cursor: cursor, size: pageSize)
                    if sort == .latest && !append {
                        var replies = result.comments
                        while result.hasNext, let next = result.nextCursor {
                            let nextPage = try await repository.getReplies(feedId: feedID, commentId: parentID, cursor: next, size: pageSize)
                            guard requestGeneration == generation else { return [] }
                            replies += nextPage.comments
                            if nextPage.nextCursor == next { break }
                            result = nextPage
                        }
                        page = CommentPage(comments: replies, nextCursor: result.nextCursor, hasNext: false)
                    } else {
                        page = result
                    }
                } else {
                    page = try await repository.getComments(feedId: feedID, cursor: cursor, size: pageSize, sort: sort)
                }
                guard requestGeneration == generation else {
                    return []
                }
                return [.page(page, append: append)]
            } catch {
                guard requestGeneration == generation else {
                    return []
                }
                return append ? [.loadFailed(next: true)] : [.loadFailed(next: false), .notice("댓글을 불러오지 못했어요.")]
            }
        }.prepend(append ? .beginNext : .beginLoad).eraseToAnyPublisher()
    }

    public static func limitInput(_ input: String) -> String {
        var units = Array(input.utf16.prefix(FeedCommentState.maximumInputLength))
        if let last = units.last, (0xD800...0xDBFF).contains(last) {
            units.removeLast()
        }
        return String(decoding: units, as: UTF16.self)
    }

    private static func createMessage(_ failure: CommentFailure?) -> String {
        guard let failure else {
            return "댓글 등록에 실패했어요."
        }
        if failure.code.blocksUnchangedSubmission {
            return failure.message
        }
        return failure.code == .closedFeed ? "마감된 투표에는 댓글을 남길 수 없어요." : "댓글 등록에 실패했어요."
    }

    private static func actionMessage(_ failure: CommentFailure?, deleting: Bool) -> String {
        switch failure?.code {
        case .notFound: return "이미 삭제된 댓글이에요."
        case .selfReport: return "내가 쓴 댓글은 신고할 수 없어요."
        case .alreadyReported: return "이미 신고한 댓글이에요."
        default: return deleting ? "삭제에 실패했어요." : "신고에 실패했어요."
        }
    }
}
