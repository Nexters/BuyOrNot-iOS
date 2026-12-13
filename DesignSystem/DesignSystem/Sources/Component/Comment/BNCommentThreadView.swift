//
//  BNCommentThreadView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/11/08.
//

import SnapKit
import UIKit

private enum CommentThreadLayout {
    static let indent: CGFloat = 44
    static let rootAvatarCenter: CGFloat = 16
    static let rootAvatarSize: CGFloat = 32
    static let replyAvatarCenter: CGFloat = 12
    static let firstReplySpacing: CGFloat = 26
    static let replySpacing: CGFloat = 30
    static let rowTop: CGFloat = 13
    static let rowBottom: CGFloat = 17
    static let lineWidth: CGFloat = 1.2
    static let cornerRadius: CGFloat = 10

    static func lineLayer() -> CAShapeLayer {
        let shape = CAShapeLayer()
        shape.fillColor = UIColor.clear.cgColor
        shape.strokeColor = ColorPalette.gray300.cgColor
        shape.lineWidth = lineWidth
        shape.lineCap = .round
        return shape
    }

    static func branch(from start: CGPoint, to end: CGPoint) -> UIBezierPath {
        let radius = min(cornerRadius, max(0, end.y - start.y))
        let path = UIBezierPath()
        path.move(to: start)
        path.addLine(to: CGPoint(x: start.x, y: end.y - radius))
        path.addQuadCurve(to: CGPoint(x: start.x + radius, y: end.y), controlPoint: CGPoint(x: start.x, y: end.y))
        path.addLine(to: end)
        return path
    }
}

/// 원댓글과 등록순 답글을 한 묶음으로 배치하고 프로필 사이를 연결합니다.
public final class BNCommentThreadView: UIView {
    private let root: BNCommentItemView
    private let stack = UIStackView()
    private let line = CommentThreadLayout.lineLayer()
    private var replies: [BNCommentItemView] = []

    public init(root: BNCommentItemView) {
        self.root = root
        super.init(frame: .zero)
        layer.addSublayer(line)
        stack.axis = .vertical
        stack.spacing = CommentThreadLayout.replySpacing
        addSubview(stack)
        stack.snp.makeConstraints { $0.edges.equalToSuperview() }
        stack.addArrangedSubview(root)
        stack.setCustomSpacing(CommentThreadLayout.firstReplySpacing, after: root)
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public func setReplies(_ configurations: [BNCommentItemView.Configuration]) {
        stack.arrangedSubviews.dropFirst().forEach { stack.removeArrangedSubview($0); $0.removeFromSuperview() }
        replies = configurations.map { configuration in
            let item = BNCommentItemView()
            item.setConfiguration(configuration)
            let row = UIView()
            row.addSubview(item)
            item.snp.makeConstraints {
                $0.top.trailing.bottom.equalToSuperview()
                $0.leading.equalToSuperview().offset(CommentThreadLayout.indent)
            }
            stack.addArrangedSubview(row)
            return item
        }
        setNeedsLayout()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        stack.layoutIfNeeded()
        let path = UIBezierPath()
        let start = CGPoint(x: CommentThreadLayout.rootAvatarCenter, y: CommentThreadLayout.rootAvatarSize)
        for reply in replies {
            guard let row = reply.superview else { continue }
            let frame = row.convert(row.bounds, to: self)
            path.append(CommentThreadLayout.branch(from: start, to: CGPoint(x: CommentThreadLayout.indent, y: frame.minY + CommentThreadLayout.replyAvatarCenter)))
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.frame = bounds
        line.path = path.cgPath
        CATransaction.commit()
    }
}

/// 답글 페이지의 재사용 셀에서도 같은 들여쓰기와 연결선을 사용합니다.
public final class BNCommentReplyRowView: UIView {
    private let item = BNCommentItemView()
    private let line = CommentThreadLayout.lineLayer()
    private let isLast: Bool

    public init(configuration: BNCommentItemView.Configuration, isLast: Bool) {
        self.isLast = isLast
        super.init(frame: .zero)
        layer.addSublayer(line)
        addSubview(item)
        item.setConfiguration(configuration)
        item.snp.makeConstraints {
            $0.top.equalToSuperview().offset(CommentThreadLayout.rowTop)
            $0.bottom.equalToSuperview().inset(CommentThreadLayout.rowBottom)
            $0.leading.equalToSuperview().offset(CommentThreadLayout.indent)
            $0.trailing.equalToSuperview()
        }
    }

    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        let start = CGPoint(x: CommentThreadLayout.rootAvatarCenter, y: 0)
        let end = CGPoint(x: CommentThreadLayout.indent, y: CommentThreadLayout.rowTop + CommentThreadLayout.replyAvatarCenter)
        let path = CommentThreadLayout.branch(from: start, to: end)
        if !isLast {
            path.move(to: start)
            path.addLine(to: CGPoint(x: start.x, y: bounds.height))
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.frame = bounds
        line.path = path.cgPath
        CATransaction.commit()
    }
}
