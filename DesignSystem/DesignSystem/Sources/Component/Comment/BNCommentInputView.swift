//
//  BNCommentInputView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNCommentInputViewDelegate: AnyObject {
    func commentInputView(_ view: BNCommentInputView, didChange text: String)
    func commentInputViewDidSubmit(_ view: BNCommentInputView)
}

public final class BNCommentInputView: UIView, UITextViewDelegate {
    public struct Configuration {
        public let text: String
        public let profileImageURL: String?
        public let votedOption: String?
        public let replyRecipient: String?
        public let isEnabled: Bool
        public let canSubmit: Bool
        public let placeholder: String
        public weak var delegate: BNCommentInputViewDelegate?

        public init(
            text: String, profileImageURL: String?, votedOption: String?, isEnabled: Bool, canSubmit: Bool,
            placeholder: String, replyRecipient: String? = nil, delegate: BNCommentInputViewDelegate?
        ) {
            self.text = text
            self.profileImageURL = profileImageURL
            self.votedOption = votedOption
            self.replyRecipient = replyRecipient
            self.isEnabled = isEnabled
            self.canSubmit = canSubmit
            self.placeholder = placeholder
            self.delegate = delegate
        }
    }

    private weak var delegate: BNCommentInputViewDelegate?
    private let divider = UIView().then {
        $0.backgroundColor = ColorPalette.gray300
    }
    private let votedLabel = BNText("", style: .b6m, color: ColorPalette.gray800).then {
        $0.textAlignment = .center
    }
    private let votedContainer = UIView()
    private let avatar = BNCommentAvatarView().then {
        $0.snp.makeConstraints {
            $0.size.equalTo(38)
        }
    }
    private let textView = UITextView().then {
        $0.backgroundColor = ColorPalette.gray200
        $0.textColor = ColorPalette.gray950
        $0.tintColor = ColorPalette.gray950
        $0.font = BNFont.uiFont(.b4m)
        let paragraph = NSMutableParagraphStyle().then {
            $0.minimumLineHeight = BNFont.lineHeight(.b4m)
            $0.maximumLineHeight = BNFont.lineHeight(.b4m)
        }
        $0.typingAttributes = [.font: BNFont.uiFont(.b4m), .foregroundColor: ColorPalette.gray950, .paragraphStyle: paragraph]
        $0.layer.cornerRadius = 24
        $0.textContainerInset = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        $0.textContainer.lineFragmentPadding = 0
        $0.isScrollEnabled = false
        $0.accessibilityIdentifier = "comment.input"
    }
    private let placeholder = BNText("", style: .b4m, color: ColorPalette.gray600).then {
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
        $0.isUserInteractionEnabled = false
    }
    private let submit = UIButton(type: .custom).then {
        $0.layer.cornerRadius = 21
        $0.accessibilityLabel = "댓글 등록"
        $0.accessibilityIdentifier = "comment.submit"
    }
    private let submitImage = BNImageView(.arrowUp, size: .init(18))
    private let row = UIView()
    private let stack = UIStackView().then {
        $0.axis = .vertical
    }
    private var textHeight: Constraint?
    private var previousImageURL: String?

    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        textView.delegate = self
        addSubview(stack)
        [divider, votedContainer, row].forEach(stack.addArrangedSubview)
        stack.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        divider.snp.makeConstraints {
            $0.height.equalTo(1)
        }
        votedContainer.addSubview(votedLabel)
        votedLabel.snp.makeConstraints {
            $0.top.equalToSuperview().offset(10)
            $0.centerX.bottom.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().offset(20)
            $0.trailing.lessThanOrEqualToSuperview().inset(20)
        }
        [avatar, textView, placeholder, submit].forEach(row.addSubview)
        textView.snp.makeConstraints {
            $0.top.equalToSuperview().offset(10)
            $0.bottom.equalToSuperview().inset(20)
            $0.leading.equalTo(avatar.snp.trailing).offset(8)
            $0.trailing.equalTo(submit.snp.leading).offset(-8)
            textHeight = $0.height.equalTo(BNFont.lineHeight(.b4m) + 24).constraint
        }
        avatar.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.bottom.equalTo(textView).offset(-2)
        }
        submit.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(20)
            $0.bottom.equalTo(textView)
            $0.width.equalTo(46)
            $0.height.equalTo(42)
        }
        placeholder.snp.makeConstraints {
            $0.leading.trailing.equalTo(textView).inset(16)
            $0.top.equalTo(textView).offset(12)
        }
        submit.addSubview(submitImage)
        submitImage.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
        submitImage.isUserInteractionEnabled = false
        submit.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentInputViewDidSubmit(self)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        if textView.text != configuration.text, textView.markedTextRange == nil {
            textView.text = configuration.text
        }
        if previousImageURL != configuration.profileImageURL {
            previousImageURL = configuration.profileImageURL
            avatar.setConfiguration(.init(imageURL: configuration.profileImageURL))
        }
        textView.isEditable = configuration.isEnabled
        if !configuration.isEnabled {
            textView.resignFirstResponder()
        }
        textView.isSelectable = configuration.isEnabled
        placeholder.text = configuration.placeholder
        placeholder.apply(style: .b4m, color: configuration.isEnabled ? ColorPalette.gray600 : ColorPalette.gray500)
        placeholder.isHidden = !configuration.text.isEmpty
        votedContainer.isHidden = configuration.votedOption == nil && configuration.replyRecipient == nil
        if let nickname = configuration.replyRecipient {
            votedLabel.attributedText = nil
            votedLabel.text = "‘\(nickname)’ 님에게 답글 남기는 중"
            votedLabel.apply(style: .b6m, color: ColorPalette.gray800)
        } else if let option = configuration.votedOption {
            let text = "‘\(option)’에 투표했어요"
            let attributed = NSMutableAttributedString(string: text)
            attributed.addAttribute(.foregroundColor, value: ColorPalette.orange100, range: (text as NSString).range(of: option))
            votedLabel.attributedText = attributed
            votedLabel.apply(style: .b6m, color: ColorPalette.gray800)
            // Apply the option color after the shared text style.
            if let styled = votedLabel.attributedText {
                let colored = NSMutableAttributedString(attributedString: styled)
                colored.addAttribute(.foregroundColor, value: ColorPalette.orange100, range: (text as NSString).range(of: option))
                votedLabel.attributedText = colored
            }
        }
        submit.isEnabled = configuration.isEnabled && configuration.canSubmit
        submit.backgroundColor = submit.isEnabled ? ColorPalette.gray950 : ColorPalette.gray100
        submitImage.image = BNImage.image(.arrowUp)?.withRenderingMode(.alwaysTemplate)
        submitImage.tintColor = submit.isEnabled ? ColorPalette.gray0 : (configuration.isEnabled ? ColorPalette.gray600 : ColorPalette.gray400)
        updateTextHeight()
    }

    public func focusInput() {
        guard textView.isEditable else { return }
        textView.becomeFirstResponder()
    }

    public func textViewDidChange(_ textView: UITextView) {
        guard textView.markedTextRange == nil else { return }
        delegate?.commentInputView(self, didChange: textView.text)
        updateTextHeight()
    }

    private func updateTextHeight() {
        let horizontalMargins: CGFloat = 40
        let avatarWidth: CGFloat = 38
        let submitWidth: CGFloat = 46
        let contentSpacing: CGFloat = 16
        let availableWidth = bounds.width - horizontalMargins - avatarWidth - submitWidth - contentSpacing
        guard availableWidth > 0 else { return }
        let lineHeight = BNFont.lineHeight(.b4m)
        let fitting = textView.sizeThatFits(CGSize(width: availableWidth, height: .greatestFiniteMagnitude)).height
        let minimum = lineHeight + 24
        let maximum = lineHeight * 5 + 24
        textHeight?.update(offset: min(max(fitting, minimum), maximum))
        textView.isScrollEnabled = fitting > maximum
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        updateTextHeight()
    }
}
