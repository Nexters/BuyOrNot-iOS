//
//  BNLottie.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Lottie
import SnapKit
import UIKit

public final class BNLottie: UIView {
    private let animationView: LottieAnimationView

    public init(
        asset: BNLottieAsset,
        size: CGSize,
        animationCompletionHandler: ((Bool) -> Void)? = nil
    ) {
        let animation = LottieAnimation.named(asset.rawValue, bundle: .designSystem)
        self.animationView = LottieAnimationView(animation: animation)
        super.init(frame: .zero)
        animationView.contentMode = .scaleAspectFit
        animationView.loopMode = .loop
        addSubview(animationView)
        snp.makeConstraints {
            $0.size.equalTo(size)
        }
        animationView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        animationView.play(completion: animationCompletionHandler)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
