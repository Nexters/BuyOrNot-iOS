//
//  BNNavigationBar.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import Then
import SnapKit
import UIKit

public protocol BNNavigationBarDelegate: AnyObject {
    func didTapLeadingButton()
}

public final class BNNavigationBar: UIView {
    public enum LeadingItem {
        case back
        case close
    }

    public weak var delegate: BNNavigationBarDelegate?

    // MARK: - View Object
    private let leadingButton = UIButton(type: .system).then {
        $0.tintColor = ColorPalette.gray950
        $0.imageView?.contentMode = .scaleAspectFit
    }
    private var titleLeading: Constraint?
    private let titleLabel = BNText("").then {
        $0.apply(style: .t1b, color: ColorPalette.gray950)
        $0.numberOfLines = 1
        $0.lineBreakMode = .byTruncatingTail
    }

    // MARK: - Life Cycle
    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        snp.makeConstraints {
            $0.height.equalTo(60)
        }
        
        [leadingButton, titleLabel].forEach(addSubview)
        leadingButton.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(10)
            $0.centerY.equalToSuperview()
            $0.size.equalTo(40)
        }
        titleLabel.snp.makeConstraints {
            titleLeading = $0.leading.equalTo(leadingButton.snp.trailing).constraint
            $0.centerY.equalToSuperview()
            $0.trailing.lessThanOrEqualToSuperview().inset(16)
        }
        
        leadingButton.addAction { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.delegate?.didTapLeadingButton()
            }
        }
    }
}

public extension BNNavigationBar {
    struct Configuration {
        public let delegate: BNNavigationBarDelegate?
        public let leadingItem: LeadingItem
        public let title: String?
        public let titleSpacing: CGFloat

        public init(leadingItem: LeadingItem = .back, title: String? = nil, titleSpacing: CGFloat = 0, delegate: BNNavigationBarDelegate? = nil) {
            self.leadingItem = leadingItem
            self.title = title
            self.titleSpacing = titleSpacing
            self.delegate = delegate
        }
    }
    
    func setConfiguration(_ configuration: BNNavigationBar.Configuration) {
        titleLeading?.update(offset: configuration.titleSpacing)
        delegate = configuration.delegate
        let leadingButtonImage = switch configuration.leadingItem {
        case .back: BNImage.image(.left)
        case .close: BNImage.image(.close)
        }
        leadingButton.setImage(leadingButtonImage?.withRenderingMode(.alwaysTemplate), for: .normal)
        leadingButton.accessibilityLabel = configuration.leadingItem == .back ? "뒤로가기" : "닫기"
        titleLabel.attributedText = nil
        titleLabel.text = configuration.title
        titleLabel.apply(style: .t1b, color: ColorPalette.gray950)
        titleLabel.isHidden = configuration.title?.isEmpty ?? true
    }
}
