//
//  BNCommentAvatarView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/10/11.
//

import Core
import SnapKit
import Then
import UIKit

import Kingfisher

public final class BNCommentAvatarView: UIImageView {
    public struct Configuration {
        public let imageURL: String?
        public init(imageURL: String?) {
            self.imageURL = imageURL
        }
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
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray300.cgColor
        contentMode = .scaleAspectFill
        clipsToBounds = true
    }

    public func setConfiguration(_ configuration: Configuration) {
        kf.cancelDownloadTask()
        kf.setImage(with: configuration.imageURL.flatMap(URL.init(string:)))
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.width, bounds.height) / 2
    }
}
