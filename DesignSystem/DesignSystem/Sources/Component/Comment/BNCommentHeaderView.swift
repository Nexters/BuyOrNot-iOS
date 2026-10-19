//
//  BNCommentHeaderView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNCommentHeaderViewDelegate: AnyObject {
    func commentHeaderView(_ view: BNCommentHeaderView, didTapSort anchor: UIView)
}

public final class BNCommentHeaderView: UIView {
    public struct Configuration {
        public let title: String
        public let showsSort: Bool
        public weak var delegate: BNCommentHeaderViewDelegate?
        public init(title: String, showsSort: Bool = true, delegate: BNCommentHeaderViewDelegate?) {
            self.title = title
            self.showsSort = showsSort
            self.delegate = delegate
        }
    }
    private weak var delegate: BNCommentHeaderViewDelegate?
    private let topLine = UIView().then {
        $0.backgroundColor = ColorPalette.gray300
    }
    private let bottomLine = UIView().then {
        $0.backgroundColor = ColorPalette.gray300
    }
    private let button = UIButton(type: .custom)

    public init() {
        super.init(frame: .zero)
        setupUI()
    }
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        [topLine, button, bottomLine].forEach(addSubview)
        topLine.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
            $0.height.equalTo(1)
        }
        button.snp.makeConstraints {
            $0.top.equalTo(topLine.snp.bottom)
            $0.trailing.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview()
        }
        bottomLine.snp.makeConstraints {
            $0.top.equalTo(button.snp.bottom)
            $0.leading.trailing.bottom.equalToSuperview()
            $0.height.equalTo(1)
        }
        button.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentHeaderView(self, didTapSort: button)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        button.isHidden = !configuration.showsSort
        bottomLine.isHidden = !configuration.showsSort
        button.snp.remakeConstraints {
            $0.top.equalTo(topLine.snp.bottom)
            $0.trailing.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview()
            if !configuration.showsSort {
                $0.height.equalTo(0)
            }
        }
        bottomLine.snp.updateConstraints {
            $0.height.equalTo(configuration.showsSort ? 1 : 0)
        }
        var buttonConfig = UIButton.Configuration.plain()
        buttonConfig.contentInsets = .init(top: 10, leading: 20, bottom: 10, trailing: 20)
        buttonConfig.attributedTitle = AttributedString(
            NSAttributedString(string: configuration.title, attributes: [.font: BNFont.uiFont(.b4m), .foregroundColor: ColorPalette.gray800]))
        buttonConfig.image = BNImage.image(.arrow_down)?.withRenderingMode(.alwaysTemplate)
        buttonConfig.baseForegroundColor = ColorPalette.gray800
        buttonConfig.imagePlacement = .trailing
        buttonConfig.imagePadding = 6
        button.configuration = buttonConfig
    }
}
