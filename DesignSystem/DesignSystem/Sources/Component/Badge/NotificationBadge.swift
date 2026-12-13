//
//  NotificationBadge.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

public final class NotificationBadge: UILabel {
    private let count: Int

    public init(count: Int) {
        self.count = count
        super.init(frame: .zero)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private var displayCount: String {
        count > 99 ? "99+" : "\(count)"
    }

    private func setupUI() {
        text = displayCount
        font = BNFont.uiFont(.t7b)
        textColor = ColorPalette.gray0
        textAlignment = .center
        backgroundColor = ColorPalette.red100
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        let horizontalInset: CGFloat = count < 10 ? 6.5 : 4
        layoutMargins = UIEdgeInsets(top: 2, left: horizontalInset, bottom: 2, right: horizontalInset)
        snp.makeConstraints {
            $0.height.greaterThanOrEqualTo(18)
        }
    }

    public override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + layoutMargins.left + layoutMargins.right, height: size.height + 4)
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        layer.masksToBounds = true
    }
}
