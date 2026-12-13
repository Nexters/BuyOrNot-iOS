//
//  PolicyViewController.swift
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

public final class PolicyViewController: UIViewController, ReactorView {
    public let reactor: PolicyReactor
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

    // MARK: - Life Cycle
    public init(reactor: PolicyReactor, onBack: (() -> Void)? = nil) {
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

    public func bind(reactor: PolicyReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(title: "약관 및 정책", delegate: self))
        view.backgroundColor = ColorPalette.gray0
        view.addSubview(navigationBar)
        view.addSubview(scrollView)
        scrollView.addSubview(contentStackView)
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
        PolicyMenu.allCases.forEach { menu in
            let button = AuthMenuButton(title: menu.title)
            button.addAction { [weak self] _ in
                self?.reactor.send(.didTapMenu(menu))
            }
            contentStackView.addArrangedSubview(button)
        }

    }

    private func render(_ state: PolicyState) {
        if lastDismissEventId != state.dismissEventId {
            lastDismissEventId = state.dismissEventId
            close()
            return
        }
        guard let menu = state.selectedMenu, let url = menu.url, presentedViewController == nil else {
            return
        }
        let viewController = AuthWebViewController()
        viewController.setConfiguration(.init(
            url: url,
            title: menu.title,
            delegate: self
        ))
        present(BNNavigationController(rootViewController: viewController), animated: true)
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
extension PolicyViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}

// MARK: - AuthWebViewControllerDelegate
extension PolicyViewController: AuthWebViewControllerDelegate {
    func didDismissWebView() {
        reactor.send(.didDismissWebView)
    }
}
