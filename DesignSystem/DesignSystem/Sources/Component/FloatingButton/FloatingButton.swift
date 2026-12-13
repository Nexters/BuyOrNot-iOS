//
//  FloatingButton.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

public final class FloatingButton: UIView {
    private var floatingState: FloatingButtonState
    private let onVoteCreate: () -> Void
    private let dimView = UIControl()
    private let containerStack = UIStackView()
    private var contextMenu: FloatingContextMenu?
    private lazy var circleButton = FloatingCircleButton(
        state: floatingState,
        onTap: { [weak self] in
            self?.handleCircleTap()
        }
    )

    public init(
        state: FloatingButtonState,
        onVoteCreate: @escaping () -> Void = {}
    ) {
        self.floatingState = state
        self.onVoteCreate = onVoteCreate
        super.init(frame: .zero)
        setupUI()
        applyState(animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(state: FloatingButtonState, animated: Bool = true) {
        floatingState = state
        applyState(animated: animated)
    }

    private func setupUI() {
        dimView.backgroundColor = ColorPalette.gray1000.withAlphaComponent(0.5)
        dimView.addAction { [weak self] _ in
            self?.update(state: .close)
        }

        containerStack.axis = .vertical
        containerStack.alignment = .trailing
        containerStack.spacing = 10
        containerStack.addArrangedSubview(circleButton)

        addSubview(dimView)
        addSubview(containerStack)
        dimView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        containerStack.snp.makeConstraints {
            $0.trailing.bottom.equalToSuperview().inset(20)
        }
    }

    private func handleCircleTap() {
        onVoteCreate()
    }

    private func applyState(animated: Bool) {
        circleButton.update(state: floatingState, animated: animated)
        switch floatingState {
        case .open:
            showMenu()
        case .close:
            hideMenu()
        }
        let animations = {
            self.dimView.alpha = self.floatingState == .open ? 1 : 0
        }
        animated ? UIView.animate(withDuration: 0.2, animations: animations) : animations()
    }

    private func showMenu() {
        guard contextMenu == nil else { return }
        let menu = FloatingContextMenu(
            menuButtons: [
                FloatingContextMenuButton(icon: .vote, text: "투표 등록") { [weak self] in
                    self?.onVoteCreate()
                    self?.update(state: .close)
                }
            ]
        )
        contextMenu = menu
        containerStack.insertArrangedSubview(menu, at: 0)
    }

    private func hideMenu() {
        guard let contextMenu else { return }
        containerStack.removeArrangedSubview(contextMenu)
        contextMenu.removeFromSuperview()
        self.contextMenu = nil
    }
}
