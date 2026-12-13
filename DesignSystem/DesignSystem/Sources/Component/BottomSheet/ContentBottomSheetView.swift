//
//  ContentBottomSheetView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

/// 내부 ContentView 바텀시트
public final class ContentBottomSheetView: UIView {
    public init(
        icon: BNImageAsset,
        title: String,
        subTitle: String,
        primaryButtonText: String,
        secondaryButtonText: String,
        didTapPrimaryButton: @escaping () -> Void,
        didTapSecondaryButton: @escaping () -> Void,
        customContent: UIView? = nil,
        dismiss: @escaping VoidCallBack
    ) {
        super.init(frame: .zero)
        setupUI(
            icon: icon,
            title: title,
            subTitle: subTitle,
            primaryButtonText: primaryButtonText,
            secondaryButtonText: secondaryButtonText,
            didTapPrimaryButton: didTapPrimaryButton,
            didTapSecondaryButton: didTapSecondaryButton,
            customContent: customContent,
            dismiss: dismiss
        )
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI(
        icon: BNImageAsset,
        title: String,
        subTitle: String,
        primaryButtonText: String,
        secondaryButtonText: String,
        didTapPrimaryButton: @escaping () -> Void,
        didTapSecondaryButton: @escaping () -> Void,
        customContent: UIView?,
        dismiss: @escaping VoidCallBack
    ) {
        let rootStack = UIStackView()
        rootStack.axis = .vertical
        rootStack.spacing = 16
        rootStack.layoutMargins = UIEdgeInsets(top: 0, left: 18, bottom: 16, right: 18)
        rootStack.isLayoutMarginsRelativeArrangement = true

        let iconContainer = UIView()
        iconContainer.backgroundColor = ColorPalette.gray300
        iconContainer.layer.cornerRadius = 14
        let iconView = BNImageView(icon, tintColor: ColorPalette.gray950, size: BNImageSize(30))
        iconContainer.addSubview(iconView)
        iconContainer.snp.makeConstraints {
            $0.size.equalTo(50)
        }
        iconView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }

        let iconRow = UIView()
        iconRow.addSubview(iconContainer)
        iconContainer.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(6)
            $0.top.bottom.equalToSuperview()
        }
        rootStack.addArrangedSubview(iconRow)

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 10
        textStack.layoutMargins = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        textStack.isLayoutMarginsRelativeArrangement = true
        textStack.addArrangedSubview(BNText(title, style: .s1sb, color: ColorPalette.gray950))
        textStack.addArrangedSubview(BNText(subTitle, style: .b4m, color: ColorPalette.gray700))
        rootStack.addArrangedSubview(textStack)

        if let customContent {
            rootStack.addArrangedSubview(customContent)
        }

        let buttonStack = UIStackView()
        buttonStack.axis = .horizontal
        buttonStack.spacing = 10
        buttonStack.distribution = .fillEqually
        buttonStack.addArrangedSubview(
            BNButton(text: primaryButtonText, type: .secondaryLarge, state: .enabled) {
                dismiss()
                didTapPrimaryButton()
            }
        )
        buttonStack.addArrangedSubview(
            BNButton(text: secondaryButtonText, type: .primary, state: .enabled) {
                dismiss()
                didTapSecondaryButton()
            }
        )
        rootStack.addArrangedSubview(buttonStack)

        addSubview(rootStack)
        rootStack.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }
}
