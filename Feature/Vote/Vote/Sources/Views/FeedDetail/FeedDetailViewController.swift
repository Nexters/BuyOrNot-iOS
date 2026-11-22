//
//  FeedDetailViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/11.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import SnapKit
import Then
import UIKit

public final class FeedDetailViewController: VoteScreenViewController, ReactorView, VoteFeedPresenting {
    public let reactor: FeedDetailReactor
    public var cancellables = Set<AnyCancellable>()

    private enum Row: Equatable {
        case feed, header, comment(Int), empty, loading
    }
    private enum MenuAction {
        case sort, comment(Int, isMine: Bool)
    }
    private let navigationBar = BNNavigationBar()
    private let feedView = VoteFeedView()
    private let commentHeader = BNCommentHeaderView()
    private let input = BNCommentInputView()
    private let tableView = UITableView(frame: .zero, style: .plain).then {
        $0.backgroundColor = ColorPalette.gray0
        $0.separatorStyle = .none
        $0.rowHeight = UITableView.automaticDimension
        $0.estimatedRowHeight = 100
        $0.keyboardDismissMode = .interactive
        $0.contentInsetAdjustmentBehavior = .never
        $0.register(UITableViewCell.self, forCellReuseIdentifier: "content")
    }
    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private let errorLabel = BNText("피드를 불러올 수 없습니다", style: .b3m, color: ColorPalette.gray600)
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventID = 0
    private var lastNoticeID = 0
    private var lastDismissEventID = 0
    private var rows: [Row] = []
    private struct CommentListSnapshot: Equatable {
        let comments: [Comment]
        let canView: Bool
        let canWrite: Bool
        let sort: CommentSort
        let updatingLikeIDs: Set<Int>
    }
    private var listSnapshot: CommentListSnapshot?
    private var menuOverlay: UIControl?
    private var menuAction: MenuAction?
    private var pendingEntry = true
    private static let paginationPrefetchDistance = 3
    private var parentState = FeedDetailState()
    private var commentState = FeedCommentState()

    public init(reactor: FeedDetailReactor, onBack: (() -> Void)? = nil) {
        self.reactor = reactor
        super.init(onBack: onBack)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        bind(reactor: reactor)
        reactor.send(.viewDidLoad)
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        handleEntry()
    }

    public func bind(reactor: FeedDetailReactor) {
        reactor.state.receive(on: DispatchQueue.main).sink { [weak self] in
            self?.render($0)
        }.store(in: &cancellables)
        reactor.comments.state.receive(on: DispatchQueue.main).sink { [weak self] in
            self?.renderComments($0)
        }.store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(delegate: self))
        view.backgroundColor = ColorPalette.gray0
        tableView.dataSource = self
        tableView.delegate = self
        let footer = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 40))
        tableView.tableFooterView = footer
        snackBar.bind(to: snackBarManager)
        [navigationBar, tableView, input, activityIndicator, errorLabel, snackBar].forEach(view.addSubview)
        navigationBar.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
        }
        tableView.snp.makeConstraints {
            $0.top.equalTo(navigationBar.snp.bottom)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(input.snp.top)
        }
        input.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }
        activityIndicator.snp.makeConstraints {
            $0.center.equalTo(view.safeAreaLayoutGuide)
        }
        errorLabel.snp.makeConstraints {
            $0.center.equalTo(activityIndicator)
            $0.leading.greaterThanOrEqualToSuperview().offset(20)
            $0.trailing.lessThanOrEqualToSuperview().inset(20)
        }
        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(input.snp.top)
        }
        tableView.isHidden = true
        input.isHidden = true
    }

    private func render(_ state: FeedDetailState) {
        let previousFeed = parentState.feed
        parentState = state
        state.phase == .loading ? activityIndicator.startAnimating() : activityIndicator.stopAnimating()
        errorLabel.isHidden = state.phase != .error
        let showsFeed = state.phase == .success && state.feed != nil
        tableView.isHidden = !showsFeed
        input.isHidden = !showsFeed
        if let feed = state.feed {
            configureFeed(feed)
            rebuildRows()
            if let previousFeed, !feed.hasSameContent(as: previousFeed), !rows.isEmpty {
                tableView.reloadRows(at: [IndexPath(row: 0, section: 0)], with: .none)
            }
        }
        if lastSnackBarEventID != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventID = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
        if lastDismissEventID != state.dismissEventID {
            lastDismissEventID = state.dismissEventID
            close()
        }
    }

    private func configureFeed(_ feed: VoteFeedData) {
        let displayed = commentState.context == nil ? feed : feed.withComments(count: commentState.count, preview: nil)
        feedView.setConfiguration(.init(data: displayed, showDivider: false, useThreadLayout: false, showsCommentPreview: false, delegate: self))
    }

    private func renderComments(_ state: FeedCommentState) {
        commentState = state
        commentHeader.setConfiguration(.init(title: state.sort == .registered ? "등록순" : "최신순", showsSort: state.canView, delegate: self))
        let context = state.context
        let placeholder = context?.isGuest == true ? "로그인 후 의견을 작성할 수 있어요." : "댓글을 남겨주세요!"
        input.setConfiguration(
            .init(
                text: state.input, profileImageURL: context?.profileImageURL,
                votedOption: context?.selectedVoteID.map {
                    $0 == 0 ? "사! 가즈아!" : "애매하긴 해"
                },
                isEnabled: state.canWrite, canSubmit: state.canSubmit, placeholder: placeholder, delegate: self))
        if let feed = parentState.feed {
            configureFeed(feed)
        }
        rebuildRows()
        if let alert = state.alert {
            reactor.comments.send(.dismissAlert)
            showAlert(config: alert) { [weak self] action in
                self?.reactor.comments.send(action)
            }
        }
        if lastNoticeID != state.noticeID, let text = state.notice {
            lastNoticeID = state.noticeID
            snackBarManager.addItem(BNSnackBarItem(text: text))
        }
        handleEntry()
    }

    private func rebuildRows(force: Bool = false) {
        guard parentState.feed != nil else { return }
        var next: [Row] = [.feed, .header]
        if !commentState.canView {
            next.append(.empty)
        } else if commentState.comments.isEmpty {
            next.append(commentState.isLoading ? .loading : .empty)
        } else {
            next += commentState.comments.map {
                .comment($0.id)
            }
            if commentState.isLoadingNext {
                next.append(.loading)
            }
        }
        let snapshot = CommentListSnapshot(comments: commentState.comments, canView: commentState.canView,
            canWrite: commentState.canWrite, sort: commentState.sort, updatingLikeIDs: commentState.updatingLikeIDs)
        guard force || next != rows || snapshot != listSnapshot else { return }
        let previousRows = rows
        rows = next
        listSnapshot = snapshot
        if previousRows.isEmpty {
            tableView.reloadData()
        } else {
            // Keep the feed and its controls attached while the comment section changes.
            UIView.performWithoutAnimation {
                tableView.performBatchUpdates {
                    if previousRows == next {
                        tableView.reloadRows(at: next.indices.dropFirst(2).map { IndexPath(row: $0, section: 0) }, with: .none)
                    } else {
                        tableView.deleteRows(at: previousRows.indices.dropFirst(2).map { IndexPath(row: $0, section: 0) }, with: .none)
                        tableView.insertRows(at: next.indices.dropFirst(2).map { IndexPath(row: $0, section: 0) }, with: .none)
                    }
                }
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.loadNextIfNeeded()
        }
    }

    private func handleEntry() {
        guard pendingEntry, view.window != nil, parentState.phase == .success, commentState.context != nil else { return }
        pendingEntry = false
        if reactor.argument.scrollToComments || reactor.argument.focusCommentInput {
            scrollToComments()
        }
        if reactor.argument.focusCommentInput && commentState.canWrite {
            input.focusInput()
        }
    }

    private func scrollToComments() {
        guard rows.count > 1 else { return }
        tableView.layoutIfNeeded()
        tableView.scrollToRow(at: IndexPath(row: 1, section: 0), at: .top, animated: true)
    }

    private func loadNextIfNeeded() {
        guard commentState.hasNext, !commentState.isLoading, !commentState.isLoadingNext,
            let last = tableView.indexPathsForVisibleRows?.map(\.row).max(), last >= rows.count - Self.paginationPrefetchDistance
        else { return }
        reactor.comments.send(.loadNext)
    }

    private func dismissMenu() {
        menuOverlay?.removeFromSuperview()
        menuOverlay = nil
        menuAction = nil
    }

    private func showMenu(anchor: UIView, action: MenuAction, titles: [String], selectedIndex: Int? = nil) {
        dismissMenu()
        view.endEditing(true)
        let overlay = UIControl()
        let popup = BNCommentMenuView()
        popup.setConfiguration(.init(titles: titles, selectedIndex: selectedIndex, delegate: self))
        menuOverlay = overlay
        menuAction = action
        overlay.addAction { [weak self] _ in
            self?.dismissMenu()
        }
        view.addSubview(overlay)
        overlay.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        overlay.addSubview(popup)
        let rect = anchor.convert(anchor.bounds, to: view)
        let size = popup.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        let leading = min(max(20, rect.maxX - size.width), max(20, view.bounds.width - size.width - 20))
        let top = min(rect.maxY + 4, max(0, view.bounds.height - size.height - view.safeAreaInsets.bottom))
        popup.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(leading)
            $0.top.equalToSuperview().offset(top)
        }
    }
}

extension FeedDetailViewController: UITableViewDataSource, UITableViewDelegate {
    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "content", for: indexPath)
        cell.selectionStyle = .none
        cell.backgroundColor = ColorPalette.gray0
        cell.contentView.subviews.forEach {
            $0.removeFromSuperview()
        }
        let content: UIView
        let insets: UIEdgeInsets
        switch rows[indexPath.row] {
        case .feed:
            content = feedView
            insets = UIEdgeInsets(top: 6, left: 0, bottom: 16, right: 0)
        case .header:
            content = commentHeader
            insets = .zero
        case .comment(let id):
            let item = BNCommentItemView()
            if let comment = commentState.comments.first(where: {
                $0.id == id
            }) {
                let tag: BNCommentItemView.Tag? =
                    comment.isAuthor
                    ? .author
                    : comment.voteChoice.map {
                        .voted($0 == .yes ? "사! 가즈아!" : "애매하긴 해")
                    }
                let bubble: BNCommentBubbleView.Kind? =
                    comment.isAuthor
                    ? nil
                    : comment.voteChoice.map {
                        $0 == .yes ? .buy : .unsure
                    }
                item.setConfiguration(
                    .init(
                        id: id, nickname: comment.nickname, profileImageURL: comment.profileImage,
                        time: CommentTimeFormatter.text(comment.createdAt), content: comment.content,
                        tag: tag, bubble: bubble, showsMenu: commentState.context?.isGuest == false,
                        actions: .init(replyCount: comment.replyCount, likeCount: comment.likeCount,
                                       isLiked: comment.isLiked, isLikeEnabled: commentState.context?.isGuest == false && !commentState.updatingLikeIDs.contains(id)), delegate: self))
            }
            let thread = BNCommentThreadView(root: item)
            if let comment = commentState.comments.first(where: { $0.id == id }) {
                thread.setReplies(comment.replies.map { reply in
                    .init(id: reply.id, nickname: reply.nickname, profileImageURL: reply.profileImage,
                          time: CommentTimeFormatter.text(reply.createdAt), content: reply.content,
                          tag: reply.isAuthor ? .author : nil, bubble: nil,
                          showsMenu: commentState.context?.isGuest == false, layout: .reply, delegate: self)
                })
            }
            content = thread
            insets = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
            if indexPath.row + 1 < rows.count, case .comment = rows[indexPath.row + 1] {
                let line = UIView().then {
                    $0.backgroundColor = ColorPalette.gray300
                }
                cell.contentView.addSubview(line)
                line.snp.makeConstraints {
                    $0.leading.trailing.equalToSuperview().inset(20)
                    $0.bottom.equalToSuperview()
                    $0.height.equalTo(1)
                }
            }
        case .empty:
            let empty = BNCommentEmptyView()
            let mode: BNCommentEmptyView.Mode =
                !commentState.canView ? .locked : .empty(canWrite: commentState.canWrite)
            empty.setConfiguration(.init(mode: mode, delegate: self))
            content = empty
            insets =
                commentState.canView
                ? UIEdgeInsets(top: 50, left: 20, bottom: 20, right: 20) : UIEdgeInsets(top: 40, left: 20, bottom: 40, right: 20)
        case .loading:
            let container = UIView()
            let spinner = UIActivityIndicatorView(style: .medium).then {
                $0.color = ColorPalette.gray950
                $0.startAnimating()
            }
            container.addSubview(spinner)
            spinner.snp.makeConstraints {
                $0.center.equalToSuperview()
                $0.size.equalTo(24)
            }
            container.snp.makeConstraints {
                $0.height.equalTo(80)
            }
            content = container
            insets = .zero
        }
        content.removeFromSuperview()
        cell.contentView.addSubview(content)
        content.snp.remakeConstraints {
            $0.edges.equalToSuperview().inset(insets)
        }
        return cell
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        loadNextIfNeeded()
    }
}

extension FeedDetailViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}

extension FeedDetailViewController: BNCommentInputViewDelegate, BNCommentEmptyViewDelegate {
    public func commentInputView(_ view: BNCommentInputView, didChange text: String) {
        reactor.comments.send(.changeInput(text))
    }
    public func commentInputViewDidSubmit(_ view: BNCommentInputView) {
        reactor.comments.send(.submit)
    }
    public func commentEmptyViewDidRequestWriting(_ view: BNCommentEmptyView) {
        input.focusInput()
    }
}

extension FeedDetailViewController: BNCommentHeaderViewDelegate, BNCommentItemViewDelegate, BNCommentMenuViewDelegate {
    public func commentHeaderView(_ view: BNCommentHeaderView, didTapSort anchor: UIView) {
        showMenu(anchor: anchor, action: .sort, titles: ["등록순", "최신순"], selectedIndex: commentState.sort == .registered ? 0 : 1)
    }
    public func commentItemView(_ view: BNCommentItemView, didTapMenuFor commentID: Int, anchor: UIView) {
        guard
            let comment = commentState.comment(id: commentID)
        else { return }
        showMenu(anchor: anchor, action: .comment(commentID, isMine: comment.isMine), titles: [comment.isMine ? "삭제하기" : "신고하기"])
    }
    public func commentMenuView(_ view: BNCommentMenuView, didSelect index: Int) {
        let action = menuAction
        dismissMenu()
        switch action {
        case .sort: reactor.comments.send(.selectSort(index == 0 ? .registered : .latest))
        case .comment(let id, let isMine): reactor.comments.send(isMine ? .requestDelete(id) : .requestReport(id))
        case .none: break
        }
    }
}

extension FeedDetailViewController: VoteFeedViewDelegate {
    func feedView(_ view: VoteFeedView, didReceive event: VoteFeedEvent, feed: VoteFeedData) {
        if case .comments = event {
            scrollToComments()
            return
        }
        presentFeedEvent(event, feed: feed, source: view) { [weak self] event in
            switch event {
            case .delete: self?.reactor.send(.deleteFeed)
            case .report: self?.reactor.send(.reportFeed)
            case .block: self?.reactor.send(.blockUser)
            case .vote(let id): self?.reactor.send(.vote(id))
            case .copiedLink: self?.reactor.send(.didCopyShareLink)
            default: break
            }
        }
    }
}

extension FeedDetailViewController {
    public func commentItemView(_ view: BNCommentItemView, didTapReplyFor commentID: Int) {
        guard let root = commentState.comments.first(where: { $0.id == commentID }),
              let context = commentState.context else { return }
        let thread = CommentRepliesViewController(reactor: reactor.comments.replyReactor(parent: root), root: root, context: context)
        thread.onClose = { [weak self] in self?.reactor.send(.refreshAfterReplies) }
        navigationController?.pushViewController(thread, animated: true)
    }
    public func commentItemView(_ view: BNCommentItemView, didTapLikeFor commentID: Int) {
        reactor.comments.send(.toggleLike(commentID))
    }
}
