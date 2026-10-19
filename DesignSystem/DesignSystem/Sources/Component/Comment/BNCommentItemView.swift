//
//  BNCommentItemView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNCommentItemViewDelegate: AnyObject {
    func commentItemView(_ view: BNCommentItemView, didTapMenuFor commentID: Int, anchor: UIView)
}

public final class BNCommentItemView: UIView {
    public enum Tag {
        case author
        case voted(String)
    }
    public struct Configuration {
        public let id: Int
        public let nickname: String
        public let profileImageURL: String?
        public let time: String
        public let content: String
        public let tag: Tag?
        public let bubble: BNCommentBubbleView.Kind?
        public let showsMenu: Bool
        public weak var delegate: BNCommentItemViewDelegate?

        public init(
            id: Int, nickname: String, profileImageURL: String?, time: String, content: String, tag: Tag?,
            bubble: BNCommentBubbleView.Kind?, showsMenu: Bool, delegate: BNCommentItemViewDelegate?
        ) {
            self.id = id
            self.nickname = nickname
            self.profileImageURL = profileImageURL
            self.time = time
            self.content = content
            self.tag = tag
            self.bubble = bubble
            self.showsMenu = showsMenu
            self.delegate = delegate
        }
    }

    private weak var delegate: BNCommentItemViewDelegate?
    private var commentID = 0
    private let avatar = BNCommentAvatarView().then {
        $0.snp.makeConstraints {
            $0.size.equalTo(32)
        }
    }
    private let bubble = BNCommentBubbleView().then {
        $0.snp.makeConstraints {
            $0.width.equalTo(24)
            $0.height.equalTo(25.5)
        }
    }
    private let nickname = BNText("", style: .t5b, color: ColorPalette.gray950).then {
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
        $0.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }
    private let separator = BNText("", style: .b7m, color: ColorPalette.gray600).then {
        $0.numberOfLines = 1
    }
    private let time = BNText("", style: .b6m, color: ColorPalette.gray600).then {
        $0.numberOfLines = 1
        $0.setContentCompressionResistancePriority(.required, for: .horizontal)
    }
    private let tagLabel = BNText("", style: .b7m).then {
        $0.numberOfLines = 1
    }
    private let tagContainer = UIView().then {
        $0.layer.cornerRadius = 4
    }
    private let moreButton = UIButton(type: .system).then {
        $0.setImage(BNImage.image(.combined_shape)?.withRenderingMode(.alwaysTemplate), for: .normal)
        $0.tintColor = ColorPalette.gray500
        $0.accessibilityLabel = "댓글 더보기"
        $0.snp.makeConstraints {
            $0.size.equalTo(20)
        }
    }
    private let content = BNText("", style: .b4m, color: ColorPalette.gray900)
    private let heading = UIStackView().then {
        $0.axis = .horizontal
        $0.alignment = .center
        $0.spacing = 6
    }
    private let textStack = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 6
    }

    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        [avatar, textStack, bubble].forEach(addSubview)
        [nickname, separator, time, tagContainer, UIView(), moreButton].forEach(heading.addArrangedSubview)
        heading.setCustomSpacing(4, after: separator)
        [heading, content].forEach(textStack.addArrangedSubview)
        tagContainer.addSubview(tagLabel)
        tagLabel.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 2, left: 4, bottom: 2, right: 4))
        }
        avatar.snp.makeConstraints {
            $0.leading.top.equalToSuperview()
            $0.bottom.lessThanOrEqualToSuperview()
        }
        bubble.snp.makeConstraints {
            $0.leading.equalTo(avatar).offset(14)
            $0.top.equalTo(avatar).offset(-6)
        }
        textStack.snp.makeConstraints {
            $0.top.trailing.bottom.equalToSuperview()
            $0.leading.equalTo(avatar.snp.trailing).offset(12)
        }
        moreButton.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentItemView(self, didTapMenuFor: commentID, anchor: moreButton)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        commentID = configuration.id
        delegate = configuration.delegate
        avatar.setConfiguration(.init(imageURL: configuration.profileImageURL))
        nickname.text = configuration.nickname
        nickname.apply(style: .t5b, color: ColorPalette.gray950)
        separator.text = "∙"
        time.text = configuration.time
        time.apply(style: .b6m, color: ColorPalette.gray600)
        content.text = configuration.content
        content.apply(style: .b4m, color: ColorPalette.gray900)
        moreButton.isHidden = !configuration.showsMenu
        tagContainer.isHidden = configuration.tag == nil
        switch configuration.tag {
        case .author:
            tagLabel.text = "작성자"
            tagLabel.apply(style: .b7m, color: ColorPalette.orange100)
            tagContainer.backgroundColor = ColorPalette.orange50
        case .voted(let text):
            tagLabel.text = text
            tagLabel.apply(style: .b7m, color: ColorPalette.gray800)
            tagContainer.backgroundColor = ColorPalette.gray200
        case .none: break
        }
        bubble.isHidden = configuration.bubble == nil
        if let kind = configuration.bubble {
            bubble.setConfiguration(.init(kind: kind))
        }
    }
}
