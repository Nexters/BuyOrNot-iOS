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
    func commentItemView(_ view: BNCommentItemView, didTapReplyFor commentID: Int)
    func commentItemView(_ view: BNCommentItemView, didTapLikeFor commentID: Int)
}

public extension BNCommentItemViewDelegate {
    func commentItemView(_ view: BNCommentItemView, didTapReplyFor commentID: Int) {}
    func commentItemView(_ view: BNCommentItemView, didTapLikeFor commentID: Int) {}
}

public final class BNCommentItemView: UIView {
    public struct Actions {
        public let replyCount: Int?
        public let likeCount: Int
        public let isLiked: Bool
        public let isLikeEnabled: Bool
        public init(replyCount: Int? = nil, likeCount: Int, isLiked: Bool, isLikeEnabled: Bool) {
            self.replyCount = replyCount
            self.likeCount = likeCount
            self.isLiked = isLiked
            self.isLikeEnabled = isLikeEnabled
        }
    }
    private enum Layout {
        static let actionSpacing: CGFloat = 8
        static let iconSpacing: CGFloat = 4
        static let actionIconSize: CGFloat = 13
        static let maximumCount = 99
    }
    public enum Tag {
        case author
        case voted(String)
    }
    public enum LayoutStyle { case comment, reply }

    public struct Configuration {
        public let id: Int
        public let nickname: String
        public let profileImageURL: String?
        public let time: String
        public let content: String
        public let tag: Tag?
        public let bubble: BNCommentBubbleView.Kind?
        public let showsMenu: Bool
        public let actions: Actions?
        public let layout: LayoutStyle
        public weak var delegate: BNCommentItemViewDelegate?

        public init(
            id: Int, nickname: String, profileImageURL: String?, time: String, content: String, tag: Tag?,
            bubble: BNCommentBubbleView.Kind?, showsMenu: Bool, actions: Actions? = nil, layout: LayoutStyle = .comment, delegate: BNCommentItemViewDelegate?
        ) {
            self.id = id
            self.nickname = nickname
            self.profileImageURL = profileImageURL
            self.time = time
            self.content = content
            self.tag = tag
            self.bubble = bubble
            self.showsMenu = showsMenu
            self.actions = actions
            self.layout = layout
            self.delegate = delegate
        }
    }

    private weak var delegate: BNCommentItemViewDelegate?
    private var commentID = 0
    private var bodyLeading: Constraint?
    private let actionsStack = UIStackView().then {
        $0.axis = .horizontal
        $0.alignment = .center
        $0.spacing = Layout.actionSpacing
    }
    private let replyButton = UIButton(type: .custom)
    private let likeButton = UIButton(type: .custom)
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
        $0.setImage(BNImage.image(.combinedShape)?.withRenderingMode(.alwaysTemplate), for: .normal)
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
        $0.spacing = 8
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
        [heading, content, actionsStack].forEach(textStack.addArrangedSubview)
        actionsStack.addArrangedSubview(replyButton)
        actionsStack.addArrangedSubview(likeButton)
        actionsStack.addArrangedSubview(UIView())
        heading.snp.makeConstraints { $0.height.greaterThanOrEqualTo(20) }
        replyButton.accessibilityIdentifier = "comment.reply"
        likeButton.accessibilityIdentifier = "comment.like"
        replyButton.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentItemView(self, didTapReplyFor: commentID)
        }
        likeButton.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentItemView(self, didTapLikeFor: commentID)
        }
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
            bodyLeading = $0.leading.equalTo(avatar.snp.trailing).offset(12).constraint
        }
        moreButton.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentItemView(self, didTapMenuFor: commentID, anchor: moreButton)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        let isReply = configuration.layout == .reply
        avatar.snp.updateConstraints { $0.size.equalTo(isReply ? 24 : 32) }
        bodyLeading?.update(offset: isReply ? 8 : 12)
        commentID = configuration.id
        delegate = configuration.delegate
        avatar.setConfiguration(.init(imageURL: configuration.profileImageURL))
        nickname.text = configuration.nickname
        nickname.apply(style: .t5b, color: ColorPalette.gray950)
        separator.text = "∙"
        time.text = configuration.time
        time.apply(style: .b6m, color: ColorPalette.gray600)
        content.text = configuration.content
        content.apply(style: isReply ? .commentReply : .b4m, color: ColorPalette.gray900)
        moreButton.isHidden = !configuration.showsMenu
        actionsStack.isHidden = isReply || configuration.actions == nil
        if let actions = configuration.actions {
            replyButton.isHidden = actions.replyCount == nil
            if let count = actions.replyCount {
                let title = count > 0 ? Self.displayCount(count) : "답글쓰기"
                configureAction(replyButton, title: title, icon: .comment, color: ColorPalette.gray600)
                replyButton.accessibilityLabel = count > 0 ? "답글 \(count)개 보기" : "답글쓰기"
            }
            let title = actions.likeCount > 0 ? Self.displayCount(actions.likeCount) : "공감"
            configureAction(likeButton, title: title, icon: .heartFill, color: actions.isLiked ? ColorPalette.commentLikeSelected : ColorPalette.gray600)
            likeButton.isEnabled = actions.isLikeEnabled
            likeButton.accessibilityLabel = "공감 \(actions.likeCount)개"
            likeButton.accessibilityValue = actions.isLiked ? "공감함" : "공감 안 함"
            likeButton.accessibilityTraits = actions.isLiked ? [.button, .selected] : [.button]
        }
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
        bubble.isHidden = isReply || configuration.bubble == nil
        if let kind = configuration.bubble {
            bubble.setConfiguration(.init(kind: kind))
        }
    }
}

private extension BNCommentItemView {
    static func displayCount(_ count: Int) -> String {
        count > Layout.maximumCount ? "99+" : String(max(0, count))
    }

    func configureAction(_ button: UIButton, title: String, icon: BNImageAsset, color: UIColor) {
        var configuration = UIButton.Configuration.plain()
        configuration.contentInsets = .zero
        configuration.imagePadding = Layout.iconSpacing
        configuration.baseForegroundColor = color
        if let image = BNImage.image(icon) {
            let size = CGSize(width: Layout.actionIconSize, height: Layout.actionIconSize)
            configuration.image = UIGraphicsImageRenderer(size: size).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }.withRenderingMode(.alwaysTemplate)
        }
        configuration.attributedTitle = AttributedString(NSAttributedString(
            string: title, attributes: [.font: BNFont.uiFont(.b6m), .foregroundColor: color]))
        button.configuration = configuration
    }
}
