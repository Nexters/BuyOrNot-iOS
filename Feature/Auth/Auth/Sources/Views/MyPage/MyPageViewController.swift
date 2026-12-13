//
//  MyPageViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import SnapKit
import UIKit

public final class MyPageViewController: UIViewController, ReactorView {
    public let reactor: MyPageReactor
    public var cancellables = Set<AnyCancellable>()
    private var lastDismissEventId = 0
    private let onBack: (() -> Void)?

    // MARK: - View Object
    private let navigationBar = BNNavigationBar()
    private let scrollView = UIScrollView()
    private let contentStackView = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 0
    }
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventId = 0
    private let profileImageView = AuthProfileImageView()
    private let nameLabel = BNText("", style: .s1sb).then {
        $0.numberOfLines = 1
    }
    private let versionLabel = BNText("", style: .p4m, color: ColorPalette.gray600).then {
        $0.numberOfLines = 1
    }
    private var profileImageURL: String?

    // MARK: - Life Cycle
    public init(reactor: MyPageReactor, onBack: (() -> Void)? = nil) {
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
        NotificationCenter.default.publisher(for: .userProfileDidChange).receive(on: DispatchQueue.main)
            .sink { [weak self] in
                guard let user = $0.object as? User else { return }
                self?.reactor.send(.profileUpdated(user))
            }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: .profileEditLoadDidFail).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reactor.send(.profileEditLoadFailed) }.store(in: &cancellables)
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reactor.send(.viewWillAppear)
    }

    public func bind(reactor: MyPageReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(delegate: self))
        view.backgroundColor = ColorPalette.gray0
        view.addSubview(navigationBar)
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.alwaysBounceVertical = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentStackView)
        snackBar.bind(to: snackBarManager)
        view.addSubview(snackBar)
        navigationBar.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
        }
        scrollView.snp.makeConstraints {
            $0.top.equalTo(navigationBar.snp.bottom)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide)
        }
        contentStackView.snp.makeConstraints {
            $0.top.equalTo(scrollView.contentLayoutGuide).offset(10)
            $0.bottom.equalTo(scrollView.contentLayoutGuide)
            $0.leading.trailing.equalTo(scrollView.contentLayoutGuide)
            $0.width.equalTo(scrollView.frameLayoutGuide)
        }
        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
        }
        let profileStackView = UIStackView().then {
            $0.axis = .horizontal
            $0.alignment = .center
            $0.spacing = 10
        }
        profileStackView.addArrangedSubview(profileImageView)
        profileStackView.addArrangedSubview(nameLabel)
        profileStackView.addArrangedSubview(UIView())
        profileStackView.addArrangedSubview(BNImageView(.right, tintColor: ColorPalette.gray600, size: BNImageSize(14)))
        nameLabel.setContentHuggingPriority(.required, for: .horizontal)
        let profileView = UIControl()
        profileStackView.isUserInteractionEnabled = false
        profileView.accessibilityLabel = "프로필 설정"
        profileView.isAccessibilityElement = true
        profileView.accessibilityTraits = .button
        profileView.addAction { [weak self] _ in self?.reactor.send(.didTapProfile) }
        profileView.addSubview(profileStackView)
        profileStackView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(20)
        }
        contentStackView.addArrangedSubview(profileView)

        let dividerView = UIView()
        let divider = BNDivider(size: .s)
        dividerView.addSubview(divider)
        divider.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview()
            $0.top.bottom.equalToSuperview().inset(20)
        }
        contentStackView.addArrangedSubview(dividerView)

        let menuStackView = UIStackView().then {
            $0.axis = .vertical
            $0.spacing = 25
        }
        MyPageMenu.allCases.forEach { menu in
            let button = AuthMenuButton(title: menu.title)
            button.addAction { [weak self] _ in
                self?.reactor.send(.didTapMenu(menu))
            }
            menuStackView.addArrangedSubview(button)
        }
        let menuView = UIView()
        menuView.addSubview(menuStackView)
        menuStackView.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(20)
        }
        contentStackView.addArrangedSubview(menuView)

        let versionView = UIView()
        let versionTitleLabel = BNText("앱버전", style: .p4m, color: ColorPalette.gray600)
        versionTitleLabel.numberOfLines = 1
        versionTitleLabel.apply(style: .p4m, color: ColorPalette.gray600)
        versionTitleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        versionLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        versionView.addSubview(versionTitleLabel)
        versionView.addSubview(versionLabel)
        versionTitleLabel.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.top.bottom.equalToSuperview().inset(20)
        }
        versionLabel.snp.makeConstraints {
            $0.leading.greaterThanOrEqualTo(versionTitleLabel.snp.trailing).offset(8)
            $0.trailing.equalToSuperview().inset(20)
            $0.centerY.equalToSuperview()
            $0.top.greaterThanOrEqualToSuperview().offset(20)
            $0.bottom.lessThanOrEqualToSuperview().inset(20)
        }
        contentStackView.addArrangedSubview(versionView)
    }

    private func render(_ state: MyPageState) {
        if lastDismissEventId != state.dismissEventId {
            lastDismissEventId = state.dismissEventId
            close()
            return
        }
        nameLabel.text = state.user?.nickname ?? ""
        nameLabel.apply(style: .s1sb, color: ColorPalette.gray950)
        let urlString = state.user?.profileImage ?? ""
        if profileImageURL != urlString {
            profileImageURL = urlString
            profileImageView.update(urlString: urlString)
        }
        versionLabel.text = "v \(state.appVersion)"
        versionLabel.apply(style: .p4m, color: ColorPalette.gray600)
        if lastSnackBarEventId != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventId = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
        if let url = state.webURL, presentedViewController == nil {
            let viewController = AuthWebViewController()
            viewController.setConfiguration(.init(
                url: url,
                title: MyPageMenu.feedback.title,
                delegate: self
            ))
            present(BNNavigationController(rootViewController: viewController), animated: true)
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

// MARK: - BNNavigationBarDelegate
extension MyPageViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}

// MARK: - AuthWebViewControllerDelegate
extension MyPageViewController: AuthWebViewControllerDelegate {
    func didDismissWebView() {
        reactor.send(.didDismissWebView)
    }
}
