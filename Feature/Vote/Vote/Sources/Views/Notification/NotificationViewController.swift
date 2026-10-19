//
//  NotificationViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import Combine
import CombineReactor
import DesignSystem
import Kingfisher
import SnapKit
import UIKit

public final class NotificationViewController: VoteScreenViewController, ReactorView {
    public let reactor: NotificationReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let navigationBar = BNNavigationBar()
    private var lastDismissEventID = 0
    private let scrollView = UIScrollView()
    private let contentStack = VoteUI.stack()
    private let filterStack = VoteUI.stack(axis: .horizontal, spacing: 8)
    private let listStack = VoteUI.stack()
    private var chips: [VoteNotificationFilter: BNChip] = [:]
    private lazy var permissionBanner = makePermissionBanner()

    // MARK: - Life Cycle
    public init(reactor: NotificationReactor, onBack: (() -> Void)? = nil) {
        self.reactor = reactor
        super.init(onBack: onBack)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad(); setupUI(); bind(reactor: reactor)
    }
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
        reactor.send(.viewWillAppear)
    }

    public func bind(reactor: NotificationReactor) {
        reactor.state.receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.render($0) }.store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(title: "알림", delegate: self))
        view.backgroundColor = ColorPalette.gray0
        view.addSubview(navigationBar)
        view.addSubview(scrollView)
        scrollView.addSubview(contentStack)
        navigationBar.snp.makeConstraints { $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide) }
        scrollView.snp.makeConstraints { $0.top.equalTo(navigationBar.snp.bottom); $0.leading.trailing.bottom.equalTo(view.safeAreaLayoutGuide) }
        contentStack.snp.makeConstraints { $0.edges.equalTo(scrollView.contentLayoutGuide); $0.width.equalTo(scrollView.frameLayoutGuide) }
        for filter in VoteNotificationFilter.allCases {
            let chip = BNChip(title: filter.rawValue) { [weak self] in self?.reactor.send(.selectFilter(filter)) }
            chips[filter] = chip
            filterStack.addArrangedSubview(chip)
        }
        filterStack.addArrangedSubview(UIView())
        contentStack.addArrangedSubview(VoteUI.inset(filterStack, UIEdgeInsets(top: 10, left: 20, bottom: 0, right: 20)))
        contentStack.addArrangedSubview(permissionBanner)
        contentStack.addArrangedSubview(listStack)
    }

    private func makePermissionBanner() -> UIView {
        let row = VoteUI.stack(axis: .horizontal, spacing: 8)
        row.alignment = .center
        row.addArrangedSubview(BNImageView(.notification_fill, tintColor: ColorPalette.gray600, size: BNImageSize(16)))
        row.addArrangedSubview(BNText("투표 종료 및 결과 소식을 받아보세요", style: .b5m, color: ColorPalette.gray700))
        row.addArrangedSubview(UIView())
        row.addArrangedSubview(VoteUI.textButton("알림 켜기", style: .s5sb, color: ColorPalette.gray800) {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        let banner = VoteUI.inset(row, UIEdgeInsets(top: 12, left: 18, bottom: 12, right: 18))
        banner.layer.cornerRadius = 10
        banner.layer.borderWidth = 1
        banner.layer.borderColor = ColorPalette.gray200.cgColor
        return VoteUI.inset(banner, UIEdgeInsets(top: 16, left: 20, bottom: 0, right: 20))
    }

    private func render(_ state: NotificationViewState) {
        if lastDismissEventID != state.dismissEventID {
            lastDismissEventID = state.dismissEventID
            close()
            return
        }
        chips.forEach { filter, chip in chip.update(state: state.selectedFilter == filter ? .selected : .unselected) }
        permissionBanner.isHidden = state.isNotificationAuthorized
        VoteUI.clear(listStack)
        if state.phase == .loading {
            let indicator = UIActivityIndicatorView(style: .medium)
            indicator.startAnimating()
            listStack.addArrangedSubview(VoteUI.inset(indicator, UIEdgeInsets(top: 120, left: 0, bottom: 0, right: 0)))
        } else if state.phase == .success {
            let spacer = UIView()
            spacer.snp.makeConstraints { $0.height.equalTo(10) }
            listStack.addArrangedSubview(spacer)
            for item in state.notifications {
                listStack.addArrangedSubview(NotificationRowControl(item: item) { [weak self] in self?.reactor.send(.didTapNotification(item)) })
            }
            let footer = BNText("30일 전 알림까지 보여줘요", style: .b4m, color: ColorPalette.gray600)
            footer.textAlignment = .center
            listStack.addArrangedSubview(VoteUI.inset(footer, UIEdgeInsets(top: 10, left: 0, bottom: 0, right: 0)))
        } else {
            let empty = VoteUI.empty(image: .notification_empty_image, title: "새로운 알림이 없어요", message: "투표에 참여하고 소식을 받아보세요!")
            listStack.addArrangedSubview(VoteUI.inset(empty, UIEdgeInsets(top: 120, left: 20, bottom: 0, right: 20)))
        }
    }
}

private final class NotificationRowControl: UIControl {
    override var isHighlighted: Bool { didSet { backgroundColor = isHighlighted ? ColorPalette.gray50 : .clear } }
    init(item: NotificationItemData, onTap: @escaping () -> Void) {
        super.init(frame: .zero)
        let image = UIImageView()
        image.backgroundColor = ColorPalette.gray200
        image.contentMode = .scaleAspectFill
        image.clipsToBounds = true
        image.layer.cornerRadius = 10
        image.snp.makeConstraints { $0.size.equalTo(48) }
        image.kf.setImage(with: URL(string: item.imageURL))
        let status = VoteUI.stack([BNText(item.status, style: .b5m, color: ColorPalette.gray600), UIView(), BNText(item.timeAgo, style: .b6m, color: ColorPalette.gray600)], axis: .horizontal)
        let title = BNText(item.message, style: .s3sb, color: ColorPalette.gray950)
        title.numberOfLines = 1
        title.lineBreakMode = .byTruncatingTail
        let text = VoteUI.stack([status, title], spacing: 6)
        let row = VoteUI.stack([image, text], axis: .horizontal, spacing: 14)
        row.alignment = .center
        let content = VoteUI.stack([row, VoteUI.inset(BNDivider(size: .s), UIEdgeInsets(top: 19, left: 0, bottom: 0, right: 0))], spacing: 8)
        content.isUserInteractionEnabled = false
        addSubview(content)
        content.snp.makeConstraints { $0.top.equalToSuperview().offset(19); $0.leading.trailing.equalToSuperview().inset(20); $0.bottom.equalToSuperview() }
        addAction { _ in onTap() }
        accessibilityLabel = "\(item.status), \(item.message), \(item.timeAgo)"
        isAccessibilityElement = true
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - BNNavigationBarDelegate
extension NotificationViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}
