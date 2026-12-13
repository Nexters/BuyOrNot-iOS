//
//  OptionBottomSheetView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import UIKit

public protocol OptionBottomSheetDisplayable: Equatable {
    var title: String { get }
}

/// Wheel Picker 바텀시트
public final class OptionBottomSheetView<Item: OptionBottomSheetDisplayable>: UIView {
    private enum Layout {
        static var fadeHeight: CGFloat { 70 }
    }
    private let rootStack = UIStackView()
    private let scrollView = OptionBottomSheetScrollView()
    private var selectedRow: UIView?
    private var didScrollToSelection = false
    private let selectedItem: Item?
    private let items: [Item]
    private let didSelectItem: (Item) -> Void

    public init(
        title: String,
        selectedItem: Item?,
        items: [Item],
        didSelectItem: @escaping (Item) -> Void = { _ in }
    ) {
        self.selectedItem = selectedItem
        self.items = items
        self.didSelectItem = didSelectItem
        super.init(frame: .zero)
        setupUI(title: title)
        scrollView.didLayout = { [weak self] in self?.scrollToSelection() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI(title: String) {
        rootStack.axis = .vertical
        rootStack.spacing = 20
        rootStack.layoutMargins = UIEdgeInsets(top: 0, left: 24, bottom: 0, right: 24)
        rootStack.isLayoutMarginsRelativeArrangement = true
        rootStack.addArrangedSubview(BNText(title, style: .s1sb, color: ColorPalette.gray950))

        let listStack = UIStackView()
        listStack.axis = .vertical
        listStack.spacing = 18
        items.forEach { item in
            let row = optionRow(item)
            listStack.addArrangedSubview(row)
        }

        scrollView.showsVerticalScrollIndicator = false
        scrollView.addSubview(listStack)
        listStack.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide)
            $0.width.equalTo(scrollView.frameLayoutGuide)
        }
        let spacer = UIView()
        spacer.snp.makeConstraints { $0.height.equalTo(Layout.fadeHeight) }
        listStack.addArrangedSubview(spacer)
        let listView = UIView()
        listView.addSubview(scrollView)
        scrollView.snp.makeConstraints { $0.edges.equalToSuperview() }
        let fadeView = OptionBottomSheetFadeView()
        listView.addSubview(fadeView)
        fadeView.snp.makeConstraints {
            $0.leading.trailing.bottom.equalToSuperview()
            $0.height.equalTo(Layout.fadeHeight)
        }
        rootStack.addArrangedSubview(listView)

        addSubview(rootStack)
        rootStack.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }

    private func scrollToSelection() {
        guard !didScrollToSelection, scrollView.bounds.height > 0, let selectedRow else { return }
        scrollView.subviews.forEach { $0.layoutIfNeeded() }
        let rect = selectedRow.convert(selectedRow.bounds, to: scrollView)
        let maximumOffset = max(scrollView.contentSize.height - scrollView.bounds.height, 0)
        guard maximumOffset > 0, rect.height > 0 else { return }
        didScrollToSelection = true
        let offset = min(max(rect.midY - scrollView.bounds.height / 2, 0), maximumOffset)
        scrollView.setContentOffset(CGPoint(x: 0, y: offset), animated: false)
    }

    private func optionRow(_ item: Item) -> UIControl {
        let isSelected = selectedItem == item
        let row = UIControl()

        let label = BNText(
            item.title,
            style: isSelected ? .s3sb : .b3m,
            color: isSelected ? ColorPalette.gray950 : ColorPalette.gray700
        )
        let checkView = BNImageView(.check, tintColor: ColorPalette.gray950, size: BNImageSize(20))
        checkView.isHidden = !isSelected

        row.addSubview(label)
        row.addSubview(checkView)
        label.snp.makeConstraints {
            $0.leading.equalToSuperview()
            $0.top.bottom.equalToSuperview().inset(5)
            $0.trailing.lessThanOrEqualTo(checkView.snp.leading).offset(-12)
        }
        checkView.snp.makeConstraints {
            $0.trailing.equalToSuperview()
            $0.centerY.equalToSuperview()
        }
        row.addAction { [weak self] _ in
            guard let self else { return }
            self.didSelectItem(item)
        }
        if isSelected { selectedRow = row }
        return row
    }
}

private final class OptionBottomSheetFadeView: UIView {
    private let gradient = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        gradient.colors = [ColorPalette.gray0.withAlphaComponent(0).cgColor, ColorPalette.gray0.cgColor]
        layer.addSublayer(gradient)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
    }
}

private final class OptionBottomSheetScrollView: UIScrollView {
    var didLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        didLayout?()
    }
}
