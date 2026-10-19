//
//  AccountSettingViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import SnapKit
import UIKit

public final class AccountSettingViewController: UIViewController, ReactorView, BNAlertPresentable {
    public let reactor: AccountSettingReactor
    public var cancellables = Set<AnyCancellable>()
    private var lastDismissEventId = 0
    private let onBack: (() -> Void)?

    // MARK: - View Object
    private let navigationBar = BNNavigationBar()
    private let scrollView = UIScrollView()
    private let contentStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.spacing = 25
        return view
    }()
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventId = 0
    private let emailLabel = {
        let view = BNText("", style: .p2m, color: ColorPalette.gray600)
        view.numberOfLines = 1
        view.lineBreakMode = .byTruncatingMiddle
        return view
    }()
    private var lastLogoutAlertEventId = 0

    // MARK: - Life Cycle
    public init(reactor: AccountSettingReactor, onBack: (() -> Void)? = nil) {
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

    public func bind(reactor: AccountSettingReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(title: "계정 설정", delegate: self))
        view.backgroundColor = ColorPalette.gray0
        view.addSubview(navigationBar)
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
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(40)
        }
        contentStackView.snp.makeConstraints {
            $0.top.equalTo(scrollView.contentLayoutGuide).offset(10)
            $0.bottom.equalTo(scrollView.contentLayoutGuide).inset(20)
            $0.leading.trailing.equalTo(scrollView.contentLayoutGuide).inset(20)
            $0.width.equalTo(scrollView.frameLayoutGuide).offset(-40)
        }
        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
        }
        AccountSettingMenu.allCases.forEach { menu in
            let button = AuthMenuButton(
                title: menu.title,
                color: menu == .deleteAccount ? ColorPalette.red100 : ColorPalette.gray950,
                trailingView: menu == .email ? emailLabel : nil
            )
            button.isEnabled = menu.hasAction
            if menu.hasAction {
                button.addAction { [weak self] _ in
                    self?.reactor.send(.didTapMenu(menu))
                }
            }
            contentStackView.addArrangedSubview(button)
        }
    }

    private func render(_ state: AccountSettingState) {
        if lastDismissEventId != state.dismissEventId {
            lastDismissEventId = state.dismissEventId
            close()
            return
        }
        emailLabel.text = state.email
        contentStackView.isUserInteractionEnabled = !state.isLoggingOut
        if lastSnackBarEventId != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventId = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
        guard lastLogoutAlertEventId != state.logoutAlertEventId else { return }
        lastLogoutAlertEventId = state.logoutAlertEventId
        guard let alert = state.alert else { return }
        showAlert(config: alert) { [weak self] action in
            self?.reactor.send(action)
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
extension AccountSettingViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}
