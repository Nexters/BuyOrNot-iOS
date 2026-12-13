//
//  BNText.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import UIKit

public final class BNText: UILabel {
    private var textStyle: BNFontStyle?
    public init(
        _ text: String,
        style: BNFontStyle? = nil,
        color: UIColor = ColorPalette.gray950
    ) {
        super.init(frame: .zero)
        self.text = text
        numberOfLines = 0
        if let style {
            apply(style: style, color: color)
        } else {
            textColor = color
        }
    }

    public init(
        attributedText: NSAttributedString,
        style: BNFontStyle? = nil,
        color: UIColor = ColorPalette.gray950
    ) {
        super.init(frame: .zero)
        self.attributedText = attributedText
        numberOfLines = 0
        if let style {
            apply(style: style, color: color)
        } else {
            textColor = color
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var intrinsicContentSize: CGSize {
        var size = super.intrinsicContentSize
        guard numberOfLines == 1, let style = textStyle, !(text?.isEmpty ?? true) else { return size }
        let scale = max(traitCollection.displayScale, 1)
        let targetLineHeight = style.config.size * style.config.lineHeightRatio
        guard size.height <= ceil(targetLineHeight * scale) / scale else { return size }
        let roundedFontHeight = ceil(font.lineHeight * scale) / scale
        size.height = ceil((roundedFontHeight + targetLineHeight - font.lineHeight) * scale) / scale
        return size
    }

    public func apply(style: BNFontStyle, color: UIColor) {
        textStyle = style
        font = BNFont.uiFont(style)
        textColor = color

        let targetLineHeight = style.config.size * style.config.lineHeightRatio
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.minimumLineHeight = targetLineHeight
        paragraphStyle.maximumLineHeight = targetLineHeight
        paragraphStyle.lineBreakMode = lineBreakMode

        var attributes: [NSAttributedString.Key: Any] = [
            .font: font as Any,
            .foregroundColor: color
        ]
        if numberOfLines != 1 {
            attributes[.paragraphStyle] = paragraphStyle
            attributes[.baselineOffset] = (targetLineHeight - font.lineHeight) / 4
        }

        if let attributedText {
            let mutableText = NSMutableAttributedString(attributedString: attributedText)
            let range = NSRange(location: 0, length: mutableText.length)
            if numberOfLines == 1 {
                mutableText.removeAttribute(.paragraphStyle, range: range)
                mutableText.removeAttribute(.baselineOffset, range: range)
            }
            mutableText.addAttributes(attributes, range: range)
            self.attributedText = mutableText
        } else if let text {
            attributedText = NSAttributedString(string: text, attributes: attributes)
        }
    }
}
