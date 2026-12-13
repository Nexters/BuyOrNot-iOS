//
//  FloatingCircleButton.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

final class FloatingCircleButton: UIControl {
    private enum Metric {
        static let iconSize: CGFloat = 24
        static let buttonSize: CGFloat = 60
    }

    private var floatingState: FloatingButtonState
    private let onTap: () -> Void
    private let iconView = UIImageView()

    init(
        state: FloatingButtonState,
        onTap: @escaping () -> Void
    ) {
        self.floatingState = state
        self.onTap = onTap
        super.init(frame: .zero)
        setupUI()
        applyAppearance(animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(state: FloatingButtonState, animated: Bool) {
        floatingState = state
        applyAppearance(animated: animated)
    }

    private func setupUI() {
        layer.cornerRadius = Metric.buttonSize / 2
        iconView.contentMode = .scaleAspectFit
        addSubview(iconView)
        snp.makeConstraints {
            $0.size.equalTo(Metric.buttonSize)
        }
        iconView.snp.makeConstraints {
            $0.center.equalToSuperview()
            $0.size.equalTo(Metric.iconSize)
        }
        addAction { [weak self] _ in
            self?.onTap()
        }
    }

    private func applyAppearance(animated: Bool) {
        let updates = {
            switch self.floatingState {
            case .open:
                self.backgroundColor = ColorPalette.gray0
                self.iconView.image = BNImage.image(.close)?.withRenderingMode(.alwaysTemplate)
                self.iconView.tintColor = ColorPalette.gray800
                self.layer.shadowOpacity = 0
            case .close:
                self.backgroundColor = ColorPalette.gray800
                self.iconView.image = BNImage.image(.plus)?.withRenderingMode(.alwaysTemplate)
                self.iconView.tintColor = ColorPalette.gray0
                self.layer.shadowColor = ColorPalette.fromHex("#313540").cgColor
                self.layer.shadowOpacity = 0.2
                self.layer.shadowRadius = 30
                self.layer.shadowOffset = CGSize(width: 0, height: 6)
            }
        }
        animated ? UIView.animate(withDuration: 0.2, animations: updates) : updates()
    }
}
