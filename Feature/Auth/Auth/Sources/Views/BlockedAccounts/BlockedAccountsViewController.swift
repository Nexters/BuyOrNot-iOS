//
//  BlockedAccountsViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import DesignSystem
import Domain
import SnapKit
import UIKit

public final class BlockedAccountsViewController: UIViewController, ReactorView {
    public let reactor: BlockedAccountsReactor
    public var cancellables = Set<AnyCancellable>()
    private var lastDismissEventId = 0
    private let onBack: (() -> Void)?

    // MARK: - View Object
    private let navigationBar = BNNavigationBar()
    private let tableView = {
        let view = UITableView(frame: .zero, style: .plain)
        view.backgroundColor = .clear
        view.separatorStyle = .none
        view.rowHeight = 62
        view.contentInset = UIEdgeInsets(top: 10, left: 0, bottom: 20, right: 0)
        view.register(BlockedAccountCell.self, forCellReuseIdentifier: BlockedAccountCell.reuseIdentifier)
        return view
    }()
    private let activityIndicator = {
        let view = UIActivityIndicatorView(style: .medium)
        view.hidesWhenStopped = true
        return view
    }()
    private let emptyStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.alignment = .center
        view.spacing = 16
        view.isHidden = true
        return view
    }()
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventId = 0
    private var renderedState = BlockedAccountsState()

    // MARK: - Life Cycle
    public init(reactor: BlockedAccountsReactor, onBack: (() -> Void)? = nil) {
        self.reactor = reactor
        self.onBack = onBack
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        bind(reactor: reactor)
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reactor.send(.viewWillAppear)
    }

    public func bind(reactor: BlockedAccountsReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(title: "차단된 사용자", delegate: self))
        view.backgroundColor = ColorPalette.gray0
        tableView.dataSource = self
        snackBar.bind(to: snackBarManager)
        let imageView = BNImageView(.blocked_empty_image, contentMode: .scaleAspectFit)
        imageView.snp.makeConstraints { $0.size.equalTo(140) }
        let titleLabel = BNText("차단된 사용자가 없어요", style: .t1b, color: ColorPalette.gray800)
        titleLabel.textAlignment = .center
        let guideLabel = BNText("사용자를 차단하면 투표를 볼 수 없어요.", style: .b5m, color: ColorPalette.gray600)
        guideLabel.textAlignment = .center
        emptyStackView.addArrangedSubview(imageView)
        emptyStackView.addArrangedSubview(titleLabel)
        emptyStackView.addArrangedSubview(guideLabel)
        emptyStackView.setCustomSpacing(6, after: titleLabel)
        view.addSubview(navigationBar)
        view.addSubview(tableView)
        view.addSubview(emptyStackView)
        view.addSubview(activityIndicator)
        view.addSubview(snackBar)
        navigationBar.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
        }
        tableView.snp.makeConstraints {
            $0.top.equalTo(navigationBar.snp.bottom)
            $0.leading.trailing.bottom.equalTo(view.safeAreaLayoutGuide)
        }
        emptyStackView.snp.makeConstraints {
            $0.center.equalTo(tableView)
            $0.leading.greaterThanOrEqualToSuperview().offset(20)
            $0.trailing.lessThanOrEqualToSuperview().inset(20)
        }
        activityIndicator.snp.makeConstraints { $0.center.equalTo(tableView) }
        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
        }
    }

    private func render(_ state: BlockedAccountsState) {
        if lastDismissEventId != state.dismissEventId {
            lastDismissEventId = state.dismissEventId
            close()
            return
        }
        renderedState = state
        tableView.isHidden = state.isLoading || state.users.isEmpty
        emptyStackView.isHidden = state.isLoading || !state.users.isEmpty
        state.isLoading ? activityIndicator.startAnimating() : activityIndicator.stopAnimating()
        tableView.reloadData()
        if lastSnackBarEventId != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventId = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
    }

    private func close() {
        if let onBack {
            onBack()
        } else if let navigationController {
            navigationController.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }
}

// MARK: - UITableViewDataSource
extension BlockedAccountsViewController: UITableViewDataSource {
    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        renderedState.users.count
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(
            withIdentifier: BlockedAccountCell.reuseIdentifier,
            for: indexPath
        ) as? BlockedAccountCell else {
            return UITableViewCell()
        }
        let user = renderedState.users[indexPath.row]
        cell.update(user: user, isUnblocking: renderedState.unblockingUserIDs.contains(user.userId)) { [weak self] in
            self?.reactor.send(.didTapUnblock(user))
        }
        return cell
    }
}

private final class BlockedAccountCell: UITableViewCell {
    static let reuseIdentifier = "BlockedAccountCell"
    private let profileImageView = AuthProfileImageView()
    private let nameLabel = BNText("", style: .p2m)
    private var onUnblock: (() -> Void)?
    private lazy var unblockButton = BNChip(title: "차단해제", state: .selected) { [weak self] in
        self?.onUnblock?()
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        onUnblock = nil
        profileImageView.update(urlString: "")
    }

    func update(user: BlockedUser, isUnblocking: Bool, onUnblock: @escaping () -> Void) {
        self.onUnblock = onUnblock
        nameLabel.text = user.nickname
        profileImageView.update(urlString: user.profileImage)
        unblockButton.isEnabled = !isUnblocking
        unblockButton.alpha = isUnblocking ? 0.5 : 1
    }

    private func setupUI() {
        backgroundColor = .clear
        selectionStyle = .none
        nameLabel.numberOfLines = 1
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        contentView.addSubview(profileImageView)
        contentView.addSubview(nameLabel)
        contentView.addSubview(unblockButton)
        profileImageView.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.centerY.equalToSuperview()
        }
        nameLabel.snp.makeConstraints {
            $0.leading.equalTo(profileImageView.snp.trailing).offset(12)
            $0.trailing.lessThanOrEqualTo(unblockButton.snp.leading).offset(-12)
            $0.centerY.equalToSuperview()
        }
        unblockButton.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(20)
            $0.centerY.equalToSuperview()
        }
    }
}

// MARK: - BNNavigationBarDelegate
extension BlockedAccountsViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}
