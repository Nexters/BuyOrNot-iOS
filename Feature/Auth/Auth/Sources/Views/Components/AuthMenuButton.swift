//
//  AuthMenuButton.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import SnapKit
import UIKit

final class AuthMenuButton: UIButton {
    override var isHighlighted: Bool {
        didSet {
            alpha = isHighlighted ? 0.5 : 1
        }
    }

    init(
        title: String,
        color: UIColor = ColorPalette.gray950,
        trailingView: UIView? = nil
    ) {
        super.init(frame: .zero)
        accessibilityLabel = title
        let label = BNText(title, style: .p1m, color: color)
        label.numberOfLines = 1
        label.apply(style: .p1m, color: color)
        label.isUserInteractionEnabled = false
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        addSubview(label)
        label.snp.makeConstraints {
            $0.leading.equalToSuperview()
            $0.top.bottom.equalToSuperview().inset(9)
        }
        if let trailingView {
            trailingView.isUserInteractionEnabled = false
            addSubview(trailingView)
            trailingView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            trailingView.snp.makeConstraints {
                $0.leading.greaterThanOrEqualTo(label.snp.trailing).offset(12)
                $0.trailing.equalToSuperview()
                $0.centerY.equalToSuperview()
                $0.top.greaterThanOrEqualToSuperview()
                $0.bottom.lessThanOrEqualToSuperview()
            }
        } else {
            label.snp.makeConstraints { $0.trailing.equalToSuperview() }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
