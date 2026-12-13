//
//  VoteUI.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import SnapKit
import UIKit

public enum VoteUI {
    public static func stack(_ views: [UIView] = [], axis: NSLayoutConstraint.Axis = .vertical, spacing: CGFloat = 0) -> UIStackView {
        let view = UIStackView(arrangedSubviews: views)
        view.axis = axis
        view.spacing = spacing
        return view
    }

    public static func inset(_ child: UIView, _ insets: UIEdgeInsets) -> UIView {
        let view = UIView()
        view.addSubview(child)
        child.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(insets)
        }
        return view
    }

    public static func iconButton(_ asset: BNImageAsset, color: UIColor, size: CGFloat = 20, action: VoidCallBack? = nil) -> UIButton {
        let button = UIButton(type: .system)
        button.tintColor = color
        button.setImage(BNImage.image(asset)?.withRenderingMode(.alwaysTemplate), for: .normal)
        button.imageView?.contentMode = .scaleAspectFit
        if let action {
            button.addAction { _ in action() }
        }
        button.snp.makeConstraints { $0.size.equalTo(size + 20) }
        button.imageView?.snp.makeConstraints { $0.size.equalTo(size) }
        return button
    }

    public static func textButton(_ text: String, style: BNFontStyle, color: UIColor, action: VoidCallBack? = nil) -> UIControl {
        let control = UIControl()
        let label = BNText(text, style: style, color: color)
        control.addSubview(label)
        label.snp.makeConstraints { $0.edges.equalToSuperview() }
        if let action {
            control.addAction { _ in action() }
        }
        control.accessibilityLabel = text
        control.isAccessibilityElement = true
        return control
    }

    public static func clear(_ stack: UIStackView) {
        stack.arrangedSubviews.forEach { stack.removeArrangedSubview($0); $0.removeFromSuperview() }
    }

    public static func empty(image: BNImageAsset, title: String, message: String? = nil, imageSize: CGFloat = 140) -> UIStackView {
        let imageView = BNImageView(image, contentMode: .scaleAspectFit)
        imageView.snp.makeConstraints { $0.size.equalTo(imageSize) }
        let titleLabel = BNText(title, style: .t1b, color: ColorPalette.gray800)
        titleLabel.textAlignment = .center
        let text = stack([titleLabel], spacing: 6)
        if let message {
            let label = BNText(message, style: .b5m, color: ColorPalette.gray600)
            label.textAlignment = .center
            text.addArrangedSubview(label)
        }
        let result = stack([imageView, text], spacing: 16)
        result.alignment = .center
        return result
    }
}

open class VoteScreenViewController: UIViewController {
    private let onBack: (() -> Void)?

    public init(onBack: (() -> Void)? = nil) {
        self.onBack = onBack
        super.init(nibName: nil, bundle: nil)
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public func close() {
        if let onBack { onBack() }
        else if let navigationController { navigationController.popViewController(animated: true) }
        else { dismiss(animated: true) }
    }
}
