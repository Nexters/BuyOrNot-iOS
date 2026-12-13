//
//  FloatingContextMenu.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

public final class FloatingContextMenu: UIView {
    private let menuButtons: [FloatingContextMenuButton]

    public init(menuButtons: [FloatingContextMenuButton]) {
        self.menuButtons = menuButtons
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        layer.cornerRadius = 12
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray100.cgColor
        layer.shadowColor = ColorPalette.fromHex("#313540").cgColor
        layer.shadowOpacity = 0.14
        layer.shadowOffset = CGSize(width: 0, height: 6)
        // Figma blur 30 corresponds to a Core Animation shadow radius of 15.
        layer.shadowRadius = 15

        let stackView = UIStackView(arrangedSubviews: menuButtons)
        stackView.axis = .vertical
        stackView.spacing = 4

        addSubview(stackView)
        stackView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(6)
            $0.top.bottom.equalToSuperview().inset(10)
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: layer.cornerRadius).cgPath
    }
}
