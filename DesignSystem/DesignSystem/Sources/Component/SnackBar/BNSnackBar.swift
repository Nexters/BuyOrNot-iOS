//
//  BNSnackBar.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import Kingfisher
import Then
import SnapKit
import UIKit

public protocol BNSnackBarDelegate: AnyObject {
    func snackBar(_ snackBar: BNSnackBar, didTapAction id: Int)
}

public final class BNSnackBar: UIView {
    public struct Configuration {
        public weak var delegate: BNSnackBarDelegate?
        public init(delegate: BNSnackBarDelegate?) {
            self.delegate = delegate
        }
    }
    private weak var delegate: BNSnackBarDelegate?
    private var actionID: Int?
    private let actionButton = UIButton(type: .custom)
    private let thumbnail = UIImageView().then {
        $0.contentMode = .scaleAspectFill
        $0.clipsToBounds = true
        $0.layer.cornerRadius = 4
        $0.snp.makeConstraints {
            $0.size.equalTo(31)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
    }

    private let iconSize: CGFloat = 16
    private let contentStack = UIStackView()
    private let textLabel = BNText("")

    public init(
        item: BNSnackBarItem,
        state: BNSnackBarState = .inactive
    ) {
        super.init(frame: .zero)
        setupUI()
        update(item: item, state: state, animated: false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func update(item: BNSnackBarItem, state: BNSnackBarState, animated: Bool = true) {
        contentStack.arrangedSubviews.forEach {
            $0.removeFromSuperview()
        }
        actionID = item.actionID
        if let imageURL = item.imageURL {
            thumbnail.kf.setImage(with: URL(string: imageURL))
            contentStack.addArrangedSubview(thumbnail)
            contentStack.setCustomSpacing(10, after: thumbnail)
        }
        contentStack.snp.updateConstraints {
            $0.leading.trailing.equalToSuperview().inset(item.imageURL == nil ? 14 : 12)
            $0.top.bottom.equalToSuperview().inset(item.imageURL == nil ? 12 : 10)
        }
        if let iconConfig = item.iconConfig {
            contentStack.addArrangedSubview(
                BNImageView(
                    iconConfig.icon,
                    tintColor: iconConfig.color,
                    size: BNImageSize(iconSize)
                )
            )
        }
        textLabel.text = item.text
        textLabel.apply(style: .b5m, color: ColorPalette.gray50)
        contentStack.addArrangedSubview(textLabel)
        if let title = item.actionTitle, item.actionID != nil {
            let spacer = UIView()
            contentStack.addArrangedSubview(spacer)
            contentStack.addArrangedSubview(actionButton)
            contentStack.setCustomSpacing(10, after: spacer)
            actionButton.setAttributedTitle(
                NSAttributedString(
                    string: title,
                    attributes: [.font: BNFont.uiFont(.b5m), .foregroundColor: ColorPalette.gray50, .underlineStyle: NSUnderlineStyle.single.rawValue]),
                for: .normal)
        }
        let animations = {
            self.alpha = state.opacity
            self.transform = CGAffineTransform(translationX: 0, y: state.offsetY)
        }
        animated ? UIView.animate(withDuration: 0.3, animations: animations) : animations()
    }

    public func bind(to manager: BNSnackBarManager) {
        manager.onChange = { [weak self] item, state in
            self?.update(item: item, state: state)
        }
        update(item: manager.currentItem, state: manager.barState, animated: false)
    }

    public override func didMoveToSuperview() {
        super.didMoveToSuperview()
        guard let superview else { return }
        snp.makeConstraints {
            $0.width.equalTo(superview).offset(-40).priority(999)
            $0.width.lessThanOrEqualTo(800)
        }
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray900
        layer.cornerRadius = 10
        alpha = 0
        layer.shadowColor = ColorPalette.gray1000.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 2
        layer.shadowOffset = CGSize(width: 0, height: 2)

        actionButton.addAction { [weak self] _ in
            guard let self, let actionID else { return }
            delegate?.snackBar(self, didTapAction: actionID)
        }
        contentStack.axis = .horizontal
        contentStack.spacing = 6
        contentStack.alignment = .center

        addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(14)
            $0.top.bottom.equalToSuperview().inset(12)
        }
    }
}
