//
//  BNFeedCommentFooterView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNFeedCommentFooterViewDelegate: AnyObject {
    func feedCommentFooterViewDidTapComments(_ view: BNFeedCommentFooterView)
}

public final class BNFeedCommentFooterView: UIView {
    public struct Configuration {
        public let voteCount: Int
        public let commentCount: Int
        public let isClosed: Bool
        public let remainingTime: String?
        public weak var delegate: BNFeedCommentFooterViewDelegate?
        public init(voteCount: Int, commentCount: Int, isClosed: Bool, remainingTime: String? = nil, delegate: BNFeedCommentFooterViewDelegate?) {
            self.voteCount = voteCount
            self.commentCount = commentCount
            self.isClosed = isClosed
            self.remainingTime = remainingTime
            self.delegate = delegate
        }
    }
    private weak var delegate: BNFeedCommentFooterViewDelegate?
    private let status = BNText("", style: .b5m, color: ColorPalette.gray600).then {
        $0.numberOfLines = 1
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
        [status, button].forEach(addSubview)
        status.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview().offset(4)
            $0.trailing.lessThanOrEqualTo(button.snp.leading).offset(-4)
        }
        button.snp.makeConstraints {
            $0.top.bottom.trailing.equalToSuperview()
        }
        button.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.feedCommentFooterViewDidTapComments(self)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        status.text = "\(Self.displayCount(configuration.voteCount))명이 투표했어요 ∙ \(configuration.isClosed ? "최종결과" : "진행중")"
        if let remainingTime = configuration.remainingTime { status.text = remainingTime }
        status.apply(style: .b5m, color: ColorPalette.gray600)
        var style = UIButton.Configuration.plain()
        style.contentInsets = .zero
        style.attributedTitle = AttributedString(
            NSAttributedString(
                string: Self.displayCount(configuration.commentCount), attributes: [.font: BNFont.uiFont(.b5m), .foregroundColor: ColorPalette.gray600]))
        style.image = BNImage.image(.comment)?.withRenderingMode(.alwaysTemplate)
        style.baseForegroundColor = ColorPalette.gray600
        style.imagePadding = 4
        button.configuration = style
        button.accessibilityLabel = "댓글 \(configuration.commentCount)개"
    }

    private static func displayCount(_ count: Int) -> String {
        count > 99 ? "99+" : String(max(0, count))
    }
}
