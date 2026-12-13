//
//  CommentRepliesViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/11/05.
//

import Combine
import Core
import DesignSystem
import Domain
import SnapKit
import UIKit

final class CommentRepliesViewController: UIViewController, BNAlertPresentable, UITableViewDataSource, UITableViewDelegate, BNCommentInputViewDelegate, BNCommentItemViewDelegate, BNNavigationBarDelegate {
    private let reactor: FeedCommentReactor
    private let root: Comment
    private let context: FeedCommentContext
    private let table = UITableView()
    private let navigationBar = BNNavigationBar()
    private let rootView = BNCommentItemView()
    private let input = BNCommentInputView()
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var state = FeedCommentState()
    private var subscriptions = Set<AnyCancellable>()
    private var noticeID = 0
    private var scrollToLatest = false
    var onClose: (() -> Void)?

    init(reactor: FeedCommentReactor, root: Comment, context: FeedCommentContext) {
        self.reactor = reactor; self.root = root; self.context = context
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ColorPalette.gray0
        navigationBar.setConfiguration(.init(title: "댓글 (1)", titleSpacing: 4, delegate: self))
        [navigationBar, table, input, rootView].forEach(view.addSubview)
        rootView.snp.makeConstraints {
            $0.top.equalTo(navigationBar.snp.bottom).offset(20)
            $0.leading.trailing.equalToSuperview().inset(20)
        }
        snackBar.bind(to: snackBarManager)
        view.addSubview(snackBar)
        snackBar.snp.makeConstraints { $0.centerX.equalToSuperview(); $0.bottom.equalTo(input.snp.top).offset(-10) }
        navigationBar.snp.makeConstraints { $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide) }
        table.snp.makeConstraints { $0.top.equalTo(rootView.snp.bottom).offset(13); $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(input.snp.top) }
        let connector = UIView()
        connector.backgroundColor = ColorPalette.gray300
        view.insertSubview(connector, at: 0)
        connector.snp.makeConstraints {
            $0.leading.equalTo(rootView).offset(16)
            $0.top.equalTo(rootView).offset(32)
            $0.bottom.equalTo(table.snp.top)
            $0.width.equalTo(1.2)
        }
        input.snp.makeConstraints { $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top) }
        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reactor.send(.reload) }, for: .valueChanged)
        table.refreshControl = refresh
        table.dataSource = self; table.delegate = self
        table.backgroundColor = ColorPalette.gray0
        table.separatorStyle = .none; table.keyboardDismissMode = .interactive
        table.rowHeight = UITableView.automaticDimension; table.estimatedRowHeight = 100
        reactor.state.receive(on: DispatchQueue.main).sink { [weak self] state in
            guard let self else { return }
            let finishedLoading = self.state.isLoading && !state.isLoading
            if self.state.isSubmitting && !state.isSubmitting && state.input.isEmpty { scrollToLatest = true }
            self.state = state
            connector.isHidden = state.comments.isEmpty
            if !state.isLoading { table.refreshControl?.endRefreshing() }
            navigationBar.setConfiguration(.init(title: "댓글 (\(Self.displayCount(state.count + 1)))", titleSpacing: 4, delegate: self))
            renderRoot(state.rootComment ?? root)
            input.setConfiguration(.init(text: state.input, profileImageURL: context.profileImageURL, votedOption: nil, isEnabled: state.canWrite, canSubmit: state.canSubmit, placeholder: context.isGuest ? "로그인 후 답글을 작성할 수 있어요." : "댓글을 남겨주세요!", replyRecipient: root.nickname, delegate: self))
            table.reloadData()
            if scrollToLatest && finishedLoading && !state.comments.isEmpty {
                scrollToLatest = false
                table.scrollToRow(at: IndexPath(row: state.comments.count - 1, section: 0), at: .bottom, animated: true)
            }
            if let alert = state.alert {
                reactor.send(.dismissAlert)
                showAlert(config: alert) { [weak self] in self?.reactor.send($0) }
            }
            if noticeID != state.noticeID, let text = state.notice {
                noticeID = state.noticeID
                snackBarManager.addItem(BNSnackBarItem(text: text))
            }
        }.store(in: &subscriptions)
        reactor.send(.configure(.init(isOwner: context.isOwner, isGuest: context.isGuest, hasVoted: context.hasVoted, isClosed: context.isClosed, selectedVoteID: nil, profileImageURL: context.profileImageURL, count: root.replyCount)))
    }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    func didTapLeadingButton() { navigationController?.popViewController(animated: true) }

    private static func displayCount(_ count: Int) -> String { count > 99 ? "99+" : String(count) }

    private func renderRoot(_ comment: Comment) {
        rootView.setConfiguration(.init(id: comment.id, nickname: comment.nickname,
            profileImageURL: comment.profileImage, time: CommentTimeFormatter.text(comment.createdAt), content: comment.content,
            tag: comment.isAuthor ? .author : comment.voteChoice.map { .voted($0 == .yes ? "사! 가즈아!" : "애매하긴 해") },
            bubble: comment.isAuthor ? nil : comment.voteChoice.map { $0 == .yes ? .buy : .unsure }, showsMenu: false,
            actions: .init(likeCount: comment.likeCount, isLiked: comment.isLiked,
                isLikeEnabled: !context.isGuest && !state.updatingLikeIDs.contains(comment.id)), delegate: self))
    }

    func commentItemView(_ view: BNCommentItemView, didTapLikeFor commentID: Int) {
        reactor.send(.toggleLike(commentID))
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent { onClose?() }
    }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { state.comments.count }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(); cell.selectionStyle = .none
        cell.backgroundColor = ColorPalette.gray0
        cell.contentView.backgroundColor = ColorPalette.gray0
        let comment = state.comments[indexPath.row]
        let row = BNCommentReplyRowView(configuration: .init(id: comment.id, nickname: comment.nickname,
            profileImageURL: comment.profileImage, time: CommentTimeFormatter.text(comment.createdAt), content: comment.content,
            tag: comment.isAuthor ? .author : nil, bubble: nil, showsMenu: !context.isGuest, layout: .reply, delegate: self),
            isLast: indexPath.row == state.comments.count - 1)
        cell.contentView.addSubview(row)
        row.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20)) }

        return cell
    }
    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        if indexPath.row == state.comments.count - 1 { reactor.send(.loadNext) }
    }
    func commentInputView(_ view: BNCommentInputView, didChange text: String) { reactor.send(.changeInput(text)) }
    func commentInputViewDidSubmit(_ view: BNCommentInputView) { reactor.send(.submit) }
    func commentItemView(_ view: BNCommentItemView, didTapMenuFor commentID: Int, anchor: UIView) {
        guard let comment = state.comments.first(where: { $0.id == commentID }) else { return }
        VoteOptionSheet.present(on: self, options: [.init(title: comment.isMine ? "삭제하기" : "신고하기") { [weak self] in
            self?.reactor.send(comment.isMine ? .requestDelete(commentID) : .requestReport(commentID))
        }])
    }
}
