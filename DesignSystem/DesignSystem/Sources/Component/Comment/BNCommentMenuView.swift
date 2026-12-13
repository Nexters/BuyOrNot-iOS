//
//  BNCommentMenuView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNCommentMenuViewDelegate: AnyObject {
    func commentMenuView(_ view: BNCommentMenuView, didSelect index: Int)
}

public final class BNCommentMenuView: UIView {
    public struct Configuration {
        public let titles: [String]
        public let selectedIndex: Int?
        public weak var delegate: BNCommentMenuViewDelegate?
        public init(titles: [String], selectedIndex: Int? = nil, delegate: BNCommentMenuViewDelegate?) {
            self.titles = titles
            self.selectedIndex = selectedIndex
            self.delegate = delegate
        }
    }
    private weak var delegate: BNCommentMenuViewDelegate?
    private let stack = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 4
    }

    public init() {
        super.init(frame: .zero)
        setupUI()
    }
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        layer.cornerRadius = 12
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray100.cgColor
        layer.shadowColor = ColorPalette.gray1000.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 4)
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 10, left: 6, bottom: 10, right: 6))
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        stack.arrangedSubviews.forEach {
            stack.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }
        for (index, title) in configuration.titles.enumerated() {
            let selected = index == configuration.selectedIndex
            let button = UIButton(type: .custom).then {
                $0.layer.cornerRadius = 8
            }
            var style = UIButton.Configuration.plain()
            style.contentInsets = .init(
                top: 8, leading: configuration.selectedIndex == nil ? 20 : 12, bottom: 8, trailing: configuration.selectedIndex == nil ? 20 : 12)
            style.attributedTitle = AttributedString(
                NSAttributedString(
                    string: title,
                    attributes: [.font: BNFont.uiFont(selected ? .t3b : .b3m), .foregroundColor: selected ? ColorPalette.gray950 : ColorPalette.gray800]))
            button.configuration = style
            button.configurationUpdateHandler = { button in
                button.backgroundColor = button.isHighlighted ? ColorPalette.gray200 : ColorPalette.gray0
            }
            if configuration.selectedIndex != nil {
                button.snp.makeConstraints {
                    $0.width.equalTo(90)
                }
            }
            button.addAction { [weak self] _ in
                guard let self else { return }
                delegate?.commentMenuView(self, didSelect: index)
            }
            stack.addArrangedSubview(button)
        }
    }
}
