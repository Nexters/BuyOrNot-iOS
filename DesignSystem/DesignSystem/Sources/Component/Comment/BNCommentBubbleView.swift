//
//  BNCommentBubbleView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

public final class BNCommentBubbleView: UIView {
    // PC Web / VoteBubble (12585:172508).
    private enum CommentStyle {
        static let width: CGFloat = 24
        static let iconFrame = CGRect(x: 5, y: 4, width: 14, height: 14)
        static let shadowOpacity: Float = 0.8
        // Figma blur 20 corresponds to a Gaussian standard deviation of 10.
        static let shadowRadius: CGFloat = 10
        static let shadowOffset = CGSize(width: 0, height: 2)

        // The exported Union outline, translated to the component's origin.
        static var outline: UIBezierPath {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 17.6875, y: 0))
            path.addCurve(to: CGPoint(x: 24, y: 6.3125),
                          controlPoint1: CGPoint(x: 21.1736, y: 0),
                          controlPoint2: CGPoint(x: 24, y: 2.8264))
            path.addLine(to: CGPoint(x: 24, y: 15.6875))
            path.addCurve(to: CGPoint(x: 17.6875, y: 22),
                          controlPoint1: CGPoint(x: 24, y: 19.1736),
                          controlPoint2: CGPoint(x: 21.1736, y: 22))
            path.addLine(to: CGPoint(x: 17.3359, y: 22))
            path.addLine(to: CGPoint(x: 14.1201, y: 25.2158))
            path.addCurve(to: CGPoint(x: 12.4131, y: 24.5088),
                          controlPoint1: CGPoint(x: 13.4902, y: 25.8456),
                          controlPoint2: CGPoint(x: 12.4132, y: 25.3996))
            path.addLine(to: CGPoint(x: 12.4131, y: 22))
            path.addLine(to: CGPoint(x: 6.3125, y: 22))
            path.addCurve(to: CGPoint(x: 0, y: 15.6875),
                          controlPoint1: CGPoint(x: 2.8264, y: 22),
                          controlPoint2: CGPoint(x: 0, y: 19.1736))
            path.addLine(to: CGPoint(x: 0, y: 6.3125))
            path.addCurve(to: CGPoint(x: 6.3125, y: 0),
                          controlPoint1: CGPoint(x: 0, y: 2.8264),
                          controlPoint2: CGPoint(x: 2.8264, y: 0))
            path.close()
            return path
        }
    }

    public enum Kind {
        case buy, unsure

        fileprivate var imageAsset: BNImageAsset {
            switch self {
            case .buy: .thumbs
            case .unsure: .thinking_face
            }
        }
    }
    public struct Configuration {
        public let kind: Kind
        public let isLarge: Bool
        public let mirrored: Bool
        public init(kind: Kind, isLarge: Bool = false, mirrored: Bool = false) {
            self.kind = kind
            self.isLarge = isLarge
            self.mirrored = mirrored
        }
    }

    private let shape = CAShapeLayer().then {
        $0.fillColor = ColorPalette.gray0.cgColor
    }
    private let voteIcon = UIImageView().then {
        $0.contentMode = .scaleAspectFit
    }
    private var isLarge = false
    private var mirrored = false

    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        isUserInteractionEnabled = false
        layer.addSublayer(shape)
        addSubview(voteIcon)
    }

    public func setConfiguration(_ configuration: Configuration) {
        isLarge = configuration.isLarge
        mirrored = configuration.mirrored
        voteIcon.image = BNImage.image(configuration.kind.imageAsset)?.withRenderingMode(.alwaysOriginal)
        shape.shadowColor = (isLarge ? ColorPalette.fromHex("#696E77") : ColorPalette.gray500).cgColor
        shape.shadowOpacity = isLarge ? 0.2 : CommentStyle.shadowOpacity
        shape.shadowRadius = isLarge ? 8 : CommentStyle.shadowRadius
        shape.shadowOffset = isLarge ? CGSize(width: 0, height: 8) : CommentStyle.shadowOffset
        setNeedsLayout()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        if !isLarge {
            layoutCommentBubble()
            return
        }
        let width: CGFloat = 72
        let body: CGFloat = 55
        let height: CGFloat = 63
        let radius: CGFloat = 15.43
        let start: CGFloat = 37
        let end: CGFloat = 54
        let unit = bounds.width / width
        let tail = (end - start) / 6 * unit
        let path = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: bounds.width, height: body * unit), cornerRadius: radius * unit)
        let x = start * unit
        path.move(to: CGPoint(x: x, y: body * unit - tail))
        path.addLine(to: CGPoint(x: end * unit, y: body * unit - tail))
        path.addLine(to: CGPoint(x: x + tail, y: height * unit - tail * 0.4))
        path.addQuadCurve(to: CGPoint(x: x, y: height * unit - tail * 0.9), controlPoint: CGPoint(x: x, y: height * unit + tail * 0.6))
        path.close()
        if mirrored {
            path.apply(CGAffineTransform(translationX: bounds.width, y: 0).scaledBy(x: -1, y: 1))
        }
        shape.frame = bounds
        shape.path = path.cgPath
        shape.shadowPath = path.cgPath
        voteIcon.frame = CGRect(x: 0, y: (body - 35) / 2, width: bounds.width, height: 35)
    }

    private func layoutCommentBubble() {
        let scale = bounds.width / CommentStyle.width
        let path = CommentStyle.outline
        path.apply(CGAffineTransform(scaleX: scale, y: scale))
        if mirrored {
            path.apply(CGAffineTransform(translationX: bounds.width, y: 0).scaledBy(x: -1, y: 1))
        }
        shape.frame = bounds
        shape.path = path.cgPath
        shape.shadowPath = path.cgPath
        shape.shadowRadius = CommentStyle.shadowRadius * scale
        shape.shadowOffset = CGSize(width: 0, height: CommentStyle.shadowOffset.height * scale)
        voteIcon.frame = CommentStyle.iconFrame.applying(CGAffineTransform(scaleX: scale, y: scale))
    }
}
