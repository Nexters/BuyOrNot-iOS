//
//  BNLoadingView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/05.
//

import SnapKit
import UIKit

public final class BNLoadingView: UIView {
    public var isLoading = false {
        didSet {
            guard oldValue != isLoading else { return }
            isHidden = !isLoading
            accessibilityViewIsModal = isLoading
            if isLoading {
                activityIndicator.startAnimating()
            } else {
                activityIndicator.stopAnimating()
            }
        }
    }

    private let activityIndicator = {
        let view = UIActivityIndicatorView(style: .large)
        view.color = ColorPalette.gray950
        view.isAccessibilityElement = true
        view.accessibilityLabel = "로딩 중"
        return view
    }()

    public init() {
        super.init(frame: .zero)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0.withAlphaComponent(0.7)
        isHidden = true
        addSubview(activityIndicator)
        activityIndicator.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }
}
