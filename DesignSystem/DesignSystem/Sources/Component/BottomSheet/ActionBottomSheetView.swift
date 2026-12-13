//
//  ActionBottomSheetView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

public struct ActionBottomSheetItem<T> {
    public let item: T
    public let icon: BNImageAsset?
    public let text: String
    public let action: (T) -> Void

    public init(
        item: T,
        icon: BNImageAsset? = nil,
        text: String,
        action: @escaping (T) -> Void
    ) {
        self.item = item
        self.icon = icon
        self.text = text
        self.action = action
    }
}

/// Vertical 버튼 바텀시트
public final class ActionBottomSheetView<Item>: UIView {
    public init(
        items: [ActionBottomSheetItem<Item>]
    ) {
        super.init(frame: .zero)
        setupUI(items: items)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI(items: [ActionBottomSheetItem<Item>]) {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 18
        stackView.layoutMargins = UIEdgeInsets(top: 6, left: 24, bottom: 30, right: 24)
        stackView.isLayoutMarginsRelativeArrangement = true

        items.forEach { item in
            let button = FloatingContextMenuButton(icon: item.icon, text: item.text) {
                item.action(item.item)
            }
            stackView.addArrangedSubview(button)
        }

        addSubview(stackView)
        stackView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }
}
