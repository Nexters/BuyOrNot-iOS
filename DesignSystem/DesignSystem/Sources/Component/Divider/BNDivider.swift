//
//  Divider.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

public final class BNDivider: UIView {
    private let size: BNDividerSize

    public init(size: BNDividerSize) {
        self.size = size
        super.init(frame: .zero)
        backgroundColor = ColorPalette.gray100
        snp.makeConstraints {
            $0.height.equalTo(size.height)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
