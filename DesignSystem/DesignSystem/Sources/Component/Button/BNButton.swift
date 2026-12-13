//
//  BNButton.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

public final class BNButton: UIButton {
    private let text: String
    private let type: BNButtonType
    private let buttonState: BNButtonState
    private let width: CGFloat?
    private let action: () -> Void
    private var contentInsets: UIEdgeInsets = .zero

    private var appearance: BNButtonAppearance {
        BNButtonAppearance(
            type: type,
            state: buttonState
        )
    }

    public init(
        text: String,
        type: BNButtonType,
        state: BNButtonState,
        width: CGFloat? = nil,
        action: @escaping () -> Void
    ) {
        self.text = text
        self.type = type
        self.buttonState = state
        self.width = width
        self.action = action
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.15) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity
                self.alpha = self.isHighlighted ? 0.8 : 1.0
            }
        }
    }

    private func setupUI() {
        let appearance = appearance
        setTitle(text, for: .normal)
        setTitleColor(appearance.textColor, for: .normal)
        titleLabel?.font = BNFont.uiFont(appearance.textStyle)
        backgroundColor = appearance.backgroundColor
        layer.cornerRadius = appearance.cornerRadius
        layer.borderWidth = appearance.borderWidth
        layer.borderColor = appearance.borderColor.cgColor
        contentInsets = UIEdgeInsets(
            top: appearance.verticalPadding,
            left: appearance.horizontalPadding,
            bottom: appearance.verticalPadding,
            right: appearance.horizontalPadding
        )
        isEnabled = buttonState == .enabled
        if let width {
            snp.makeConstraints {
                $0.width.equalTo(width)
            }
        }
        addAction { [weak self] _ in
            self?.action()
        }
    }

    public override var intrinsicContentSize: CGSize {
        guard let titleLabel else { return super.intrinsicContentSize }
        let scale = max(traitCollection.displayScale, 1)
        let targetLineHeight = appearance.textStyle.config.size * appearance.textStyle.config.lineHeightRatio
        let roundedFontHeight = ceil(titleLabel.font.lineHeight * scale) / scale
        let textHeight = ceil((roundedFontHeight + targetLineHeight - titleLabel.font.lineHeight) * scale) / scale
        return CGSize(
            width: titleLabel.intrinsicContentSize.width + contentInsets.left + contentInsets.right,
            height: textHeight + contentInsets.top + contentInsets.bottom
        )
    }
}
