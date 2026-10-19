//
//  BNImage.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import SnapKit
import UIKit

public enum BNImage {
    public static func image(_ asset: BNImageAsset) -> UIImage? {
        UIImage(named: asset.rawValue, in: .designSystem, compatibleWith: nil)
    }
}

public final class BNImageView: UIImageView {
    public init(
        _ asset: BNImageAsset,
        tintColor: UIColor? = nil,
        size: BNImageSize? = nil,
        contentMode: UIView.ContentMode = .scaleAspectFit
    ) {
        super.init(image: BNImage.image(asset)?.withRenderingMode(tintColor == nil ? .automatic : .alwaysTemplate))
        self.contentMode = contentMode
        self.tintColor = tintColor
        if let size {
            snp.makeConstraints {
                if let width = size.width {
                    $0.width.equalTo(width)
                }
                if let height = size.height {
                    $0.height.equalTo(height)
                }
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
