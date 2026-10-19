//
//  FloatingContextMenuButton.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

public final class FloatingContextMenuButton: UIControl {
    private let icon: BNImageAsset?
    private let text: String
    private let action: () -> Void

    public init(
        icon: BNImageAsset? = nil,
        text: String,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.text = text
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
            backgroundColor = isHighlighted ? ColorPalette.gray200 : ColorPalette.gray0
        }
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        layer.cornerRadius = 8

        let stackView = UIStackView()
        stackView.isUserInteractionEnabled = false
        stackView.axis = .horizontal
        stackView.spacing = 6
        stackView.alignment = .center

        if let icon {
            stackView.addArrangedSubview(
                BNImageView(icon, tintColor: ColorPalette.gray800, size: BNImageSize(14))
            )
        }
        stackView.addArrangedSubview(BNText(text, style: .b3m, color: ColorPalette.gray800))

        addSubview(stackView)
        stackView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(12)
            $0.top.bottom.equalToSuperview().inset(8)
        }
        addAction { [weak self] _ in
            self?.action()
        }
    }
}
