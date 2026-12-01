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
    private let animationCompletionHandler: ((Bool) -> Void)?

    /// Omit size when the parent layout determines the animation's bounds.
    public init(
        asset: BNLottieAsset,
        size: CGSize? = nil,
        animationCompletionHandler: ((Bool) -> Void)? = nil
    ) {
        let animation = LottieAnimation.named(asset.rawValue, bundle: .designSystem)
        self.animationView = LottieAnimationView(animation: animation)
        self.animationCompletionHandler = animationCompletionHandler
        super.init(frame: .zero)
        animationView.contentMode = .scaleAspectFit
        animationView.loopMode = .loop
        animationView.backgroundBehavior = .pauseAndRestore
        addSubview(animationView)
        if let size {
            snp.makeConstraints {
                $0.size.equalTo(size)
            }
        }
        animationView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            animationView.pause()
        } else {
            animationView.play(completion: animationCompletionHandler)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
