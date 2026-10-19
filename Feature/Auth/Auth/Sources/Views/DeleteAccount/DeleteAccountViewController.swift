//
//  DeleteAccountViewController.swift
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

public final class DeleteAccountViewController: UIViewController, ReactorView, BNAlertPresentable {
    public let reactor: DeleteAccountReactor
    public var cancellables = Set<AnyCancellable>()
    private let onBack: (() -> Void)?

    // MARK: - View Object
    private let navigationBar = BNNavigationBar()
    private let scrollView = UIScrollView()
    private let contentStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.spacing = 20
        return view
    }()
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventId = 0
    private let titleLabel = BNText("", style: .h3b)
    private let guideLabel = BNText("지금까지의 투표들이 전부 사라져요 :(", style: .p1m, color: ColorPalette.gray700)
    private let imageView = BNImageView(.delete_account, contentMode: .scaleAspectFit)
    private lazy var deleteButton = BNButton(text: "탈퇴하기", type: .primary, state: .enabled) { [weak self] in
        self?.reactor.send(.didTapDeleteAccount)
    }
    private var lastDeleteAlertEventId = 0
    private var lastDismissEventId = 0

    // MARK: - Life Cycle
    public init(reactor: DeleteAccountReactor, onBack: (() -> Void)? = nil) {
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

    public func bind(reactor: DeleteAccountReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in self?.render(state) }
            .store(in: &cancellables)
    }

    private func setupUI() {
        navigationBar.setConfiguration(.init(title: "회원탈퇴", delegate: self))
        view.backgroundColor = ColorPalette.gray0
        view.addSubview(navigationBar)
        view.addSubview(scrollView)
        scrollView.addSubview(contentStackView)
        view.addSubview(deleteButton)
        snackBar.bind(to: snackBarManager)
        view.addSubview(snackBar)
        navigationBar.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
        }
        deleteButton.snp.makeConstraints {
            $0.leading.trailing.equalTo(view.safeAreaLayoutGuide).inset(20)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(20)
        }
        scrollView.snp.makeConstraints {
            $0.top.equalTo(navigationBar.snp.bottom)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(deleteButton.snp.top).offset(-20)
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
        contentStackView.addArrangedSubview(titleLabel)
        contentStackView.addArrangedSubview(guideLabel)
        contentStackView.addArrangedSubview(imageView)
        imageView.snp.makeConstraints { $0.height.equalTo(imageView.snp.width) }

    }

    private func render(_ state: DeleteAccountState) {
        titleLabel.text = "\(state.name)님,\n살까말까를 떠나시나요?"
        deleteButton.isEnabled = !state.isDeleting
        deleteButton.alpha = state.isDeleting ? 0.5 : 1
        if lastSnackBarEventId != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventId = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
        if lastDismissEventId != state.dismissEventId {
            lastDismissEventId = state.dismissEventId
            close()
        }
        guard lastDeleteAlertEventId != state.deleteAlertEventId else { return }
        lastDeleteAlertEventId = state.deleteAlertEventId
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
extension DeleteAccountViewController: BNNavigationBarDelegate {
    public func didTapLeadingButton() {
        reactor.send(.didTapLeadingButton)
    }
}
