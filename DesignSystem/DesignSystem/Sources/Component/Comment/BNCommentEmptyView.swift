//
//  BNCommentEmptyView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public protocol BNCommentEmptyViewDelegate: AnyObject {
    func commentEmptyViewDidRequestWriting(_ view: BNCommentEmptyView)
}

public final class BNCommentEmptyView: UIView {
    public enum Mode {
        case locked, empty(canWrite: Bool), closed
    }
    public struct Configuration {
        public let mode: Mode
        public weak var delegate: BNCommentEmptyViewDelegate?
        public init(mode: Mode, delegate: BNCommentEmptyViewDelegate?) {
            self.mode = mode
            self.delegate = delegate
        }
    }

    private weak var delegate: BNCommentEmptyViewDelegate?
    private let stack = UIStackView().then {
        $0.axis = .vertical
        $0.alignment = .center
    }
    private let bubbles = UIView().then {
        $0.snp.makeConstraints {
            $0.width.equalTo(170)
            $0.height.equalTo(100)
        }
    }
    private let buy = BNCommentBubbleView()
    private let unsure = BNCommentBubbleView()
    private let icon = BNImageView(.comment_empty, size: .init(width: 84, height: 68))
    private let title = BNText("", style: .t3b).then {
        $0.textAlignment = .center
    }
    private let subtitle = BNText("", style: .s3sb, color: ColorPalette.gray1000).then {
        $0.textAlignment = .center
    }
    private let writeButton = UIButton(type: .custom).then {
        $0.layer.cornerRadius = 10
        $0.backgroundColor = ColorPalette.gray100
    }

    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        addSubview(stack)
        stack.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        [bubbles, icon, title, subtitle, writeButton].forEach(stack.addArrangedSubview)
        [buy, unsure].forEach(bubbles.addSubview)
        buy.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(6)
            $0.top.equalToSuperview().offset(27)
            $0.width.equalTo(72)
            $0.height.equalTo(63)
        }
        unsure.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(91)
            $0.top.equalToSuperview().offset(11)
            $0.width.equalTo(72)
            $0.height.equalTo(63)
        }
        buy.transform = CGAffineTransform(rotationAngle: -7.59 * .pi / 180)
        unsure.transform = CGAffineTransform(rotationAngle: 6.87 * .pi / 180)
        writeButton.addAction { [weak self] _ in
            guard let self else { return }
            delegate?.commentEmptyViewDidRequestWriting(self)
        }
    }

    public func setConfiguration(_ configuration: Configuration) {
        delegate = configuration.delegate
        bubbles.isHidden = true
        icon.isHidden = true
        subtitle.isHidden = true
        writeButton.isHidden = true
        switch configuration.mode {
        case .locked:
            bubbles.isHidden = false
            subtitle.isHidden = false
            buy.setConfiguration(.init(kind: .buy, isLarge: true, mirrored: true))
            unsure.setConfiguration(.init(kind: .unsure, isLarge: true))
            title.text = "투표 후 댓글을 볼 수 있어요!"
            title.apply(style: .s3sb, color: ColorPalette.gray950)
            subtitle.text = "당신의 선택은?"
            stack.setCustomSpacing(21, after: bubbles)
            stack.setCustomSpacing(8, after: title)
        case .empty(let canWrite):
            icon.isHidden = false
            writeButton.isHidden = !canWrite
            title.text = "첫번째 댓글을 남겨보세요!"
            title.apply(style: .t3b, color: ColorPalette.gray800)
            stack.setCustomSpacing(16, after: icon)
            stack.setCustomSpacing(12, after: title)
            var button = UIButton.Configuration.plain()
            button.contentInsets = .init(top: 12, leading: 12, bottom: 12, trailing: 12)
            button.attributedTitle = AttributedString(
                NSAttributedString(string: "댓글 쓰기", attributes: [.font: BNFont.uiFont(.s5sb), .foregroundColor: ColorPalette.gray700]))
            writeButton.configuration = button
        case .closed:
            title.text = "마감된 투표에는 댓글을 남길 수 없어요."
            title.apply(style: .b4m, color: ColorPalette.gray600)
        }
    }
}
