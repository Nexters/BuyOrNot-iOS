//
//  BNFeedCommentPreviewView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNFeedCommentPreviewViewDelegate: AnyObject {
    func feedCommentPreviewViewDidTap(_ view: BNFeedCommentPreviewView)
}

public final class BNFeedCommentPreviewView: UIControl {
    public struct Configuration {
        public let profileImageURL: String?
        public let content: String
        public weak var delegate: BNFeedCommentPreviewViewDelegate?
        public init(profileImageURL: String?, content: String, delegate: BNFeedCommentPreviewViewDelegate?) {
            self.profileImageURL = profileImageURL
            self.content = content
            self.delegate = delegate
        }
    }
    private weak var delegate: BNFeedCommentPreviewViewDelegate?
    private let avatar = BNCommentAvatarView().then {
        $0.isUserInteractionEnabled = false
    }
    private let text = BNText("", style: .b5m, color: ColorPalette.gray900).then {
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
        $0.isUserInteractionEnabled = false
    }

    public init() {
        super.init(frame: .zero)
        setupUI()
    }
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray100
        layer.cornerRadius = 12
        [avatar, text].forEach(addSubview)
        avatar.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(14)
            $0.top.bottom.equalToSuperview().inset(12)
            $0.size.equalTo(24)
        }
        text.snp.makeConstraints {
            $0.leading.equalTo(avatar.snp.trailing).offset(8)
            $0.centerY.equalToSuperview()
            $0.trailing.equalToSuperview().inset(14)
        }
        addAction { [weak self] _ in
            guard let self else { return }
            delegate?.feedCommentPreviewViewDidTap(self)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        avatar.setConfiguration(.init(imageURL: configuration.profileImageURL))
        text.text = configuration.content
        text.apply(style: .b5m, color: ColorPalette.gray900)
    }
}
