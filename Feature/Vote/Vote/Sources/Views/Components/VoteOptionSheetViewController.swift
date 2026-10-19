//
//  VoteOptionSheetViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import DesignSystem
import SnapKit
import UIKit

enum VoteOptionSheet {
    struct Option {
        let title: String
        var selected = false
        var icon: BNImageAsset?
        let action: () -> Void
    }

    @MainActor
    @discardableResult
    static func present(on presentingViewController: UIViewController, title: String? = nil, options: [Option]) -> BNBottomSheetViewController? {
        weak var sheet: BNBottomSheetViewController?
        let content = VoteUI.stack(spacing: 18)
        content.isLayoutMarginsRelativeArrangement = true
        content.layoutMargins = UIEdgeInsets(top: 0, left: 24, bottom: 48, right: 24)
        if let title {
            content.addArrangedSubview(BNText(title, style: .s1sb, color: ColorPalette.gray950))
        }
        for option in options {
            let row = UIControl()
            let labels = VoteUI.stack(axis: .horizontal, spacing: 8)
            labels.isUserInteractionEnabled = false
            labels.alignment = .center
            if let icon = option.icon {
                labels.addArrangedSubview(BNImageView(icon, tintColor: ColorPalette.gray950, size: BNImageSize(20)))
            }
            labels.addArrangedSubview(BNText(option.title, style: option.selected ? .s3sb : .b3m, color: option.selected ? ColorPalette.gray950 : ColorPalette.gray700))
            labels.addArrangedSubview(UIView())
            if option.selected {
                labels.addArrangedSubview(BNImageView(.check, tintColor: ColorPalette.gray950, size: BNImageSize(20)))
            }
            row.addSubview(labels)
            labels.snp.makeConstraints { $0.edges.equalToSuperview() }
            row.snp.makeConstraints { $0.height.equalTo(30) }
            row.addAction { _ in
                sheet?.dismissSheet(completion: option.action)
            }
            content.addArrangedSubview(row)
        }
        let controller = BNBottomSheetViewController(handleBottomSpacing: 16, contentView: content)
        sheet = controller
        return controller.show(on: presentingViewController) ? controller : nil
    }
}
