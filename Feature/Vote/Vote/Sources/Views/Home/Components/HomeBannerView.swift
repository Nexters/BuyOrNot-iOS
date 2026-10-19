//
//  HomeBannerView.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import DesignSystem
import SnapKit
import UIKit

protocol HomeBannerViewDelegate: AnyObject {
    func didTapBannerClose()
    func didTapBanner()
}

final class HomeBannerView: UIView {
    weak var delegate: HomeBannerViewDelegate?
    
    // MARK: - View Object
    private let closeButton = VoteUI.iconButton(.close, color: ColorPalette.gray500, size: 16).then {
        $0.snp.remakeConstraints { $0.size.equalTo(24) }
    }
    private let imageView = BNImageView(.feed_banner, contentMode: .scaleAspectFit).then {
        $0.layer.shadowColor = UIColor.black.cgColor
        $0.layer.shadowOpacity = 0.1
        $0.layer.shadowRadius = 4
        $0.layer.shadowOffset = CGSize(width: 0, height: 2)
    }
    private let actionButton = UIButton(type: .custom).then { button in
        var configuration = UIButton.Configuration.plain()
        configuration.attributedTitle = AttributedString(NSAttributedString(
            string: "고민되는 소비가 있나요?",
            attributes: [
                .font: BNFont.uiFont(.s4sb),
                .foregroundColor: ColorPalette.gray0
            ]
        ))
        configuration.contentInsets = .zero
        configuration.titleAlignment = .center
        configuration.cornerStyle = .fixed
        configuration.background.backgroundColor = ColorPalette.gray1000
        configuration.background.imageContentMode = .scaleToFill
        configuration.background.cornerRadius = 12
        button.configuration = configuration
    }
    
    private var renderedGradientSize = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        setupActionButtonGradient()
    }

    init() {
        super.init(frame: .zero)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        layer.cornerRadius = 20
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray300.cgColor
        layer.shadowColor = ColorPalette.fromHex("#E0E3E5").cgColor
        layer.shadowOpacity = 0.6
        layer.shadowRadius = 20
        layer.shadowOffset = CGSize(width: 0, height: 4)
    
        [closeButton, imageView, actionButton].forEach(addSubview)
        
        closeButton.snp.makeConstraints {
            $0.top.equalToSuperview().offset(16)
            $0.trailing.equalToSuperview().inset(18)
        }
        imageView.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.horizontalEdges.equalToSuperview().inset(62)
        }
        actionButton.snp.makeConstraints {
            $0.top.equalTo(imageView.snp.bottom)
            $0.height.equalTo(44)
            $0.bottom.equalToSuperview().inset(16)
            $0.horizontalEdges.equalToSuperview().inset(18)
        }
        
        actionButton.addAction { [weak self] _ in
            self?.delegate?.didTapBanner()
        }
        closeButton.addAction { [weak self] _ in
            self?.delegate?.didTapBannerClose()
        }
    }
    
    private func setupActionButtonGradient() {
        let bounds = actionButton.bounds
        guard bounds.width > 0, bounds.height > 0,
              bounds.size != renderedGradientSize,
              var configuration = actionButton.configuration,
              let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [ColorPalette.gray1000, ColorPalette.gray700].map(\.cgColor) as CFArray,
                locations: [0, 1]
              ) else { return }

        configuration.background.image = UIGraphicsImageRenderer(size: bounds.size).image { rendererContext in
            let center = CGPoint(x: bounds.width / 2, y: bounds.height / 2)
            rendererContext.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: bounds.width,
                options: .drawsAfterEndLocation
            )
        }
        renderedGradientSize = bounds.size
        actionButton.configuration = configuration
    }
}
