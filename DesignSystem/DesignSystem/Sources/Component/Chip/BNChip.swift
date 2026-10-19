//
//  BNChip.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

public final class BNChip: UIControl {
    public enum ChipState {
        case selected
        case unselected
        case hover
    }

    private let title: String
    private var chipState: ChipState
    private let onTap: () -> Void
    private let label = BNText("")

    public init(
        title: String,
        state: ChipState = .unselected,
        onTap: @escaping () -> Void = {}
    ) {
        self.title = title
        self.chipState = state
        self.onTap = onTap
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(state: ChipState) {
        chipState = state
        applyAppearance()
    }

    private var fontStyle: BNFontStyle {
        switch chipState {
        case .selected:
            return .s5sb
        case .unselected, .hover:
            return .b5m
        }
    }

    private var foregroundColor: UIColor {
        switch chipState {
        case .selected:
            return ColorPalette.gray0
        case .unselected, .hover:
            return ColorPalette.gray950
        }
    }

    private var fillColor: UIColor {
        switch chipState {
        case .selected:
            return ColorPalette.gray950
        case .unselected:
            return ColorPalette.gray0
        case .hover:
            return ColorPalette.gray200
        }
    }

    private func setupUI() {
        layer.cornerRadius = 18
        addSubview(label)
        label.text = title
        label.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(12)
            $0.top.bottom.equalToSuperview().inset(10)
        }
        snp.makeConstraints {
            $0.height.equalTo(36)
        }
        addAction { [weak self] _ in
            self?.onTap()
        }
        applyAppearance()
    }

    private func applyAppearance() {
        label.apply(style: fontStyle, color: foregroundColor)
        backgroundColor = fillColor
        layer.borderWidth = chipState == .unselected ? 1 : 0
        layer.borderColor = ColorPalette.gray300.cgColor
    }
}
