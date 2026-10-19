//
//  VoteOptionControl.swift
//  Vote
//
//  Created by 문종식 on 2026/10/12.
//

import Core
import DesignSystem
import Kingfisher
import SnapKit
import Then
import UIKit

protocol VoteOptionControlDelegate: AnyObject {
    func voteOptionControl(_ control: VoteOptionControl, didTap optionID: Int)
}

final class VoteOptionControl: UIControl {
    struct Configuration {
        let option: VoteOption
        let percent: Int
        let showResults: Bool
        let black: Bool
        let plain: Bool
        let selected: Bool
        let isEnabled: Bool
        let animated: Bool
        weak var delegate: VoteOptionControlDelegate?
    }

    private enum Layout {
        static let animationDuration: TimeInterval = 0.6
        static let height: CGFloat = 46
        static let cornerRadius: CGFloat = 12
        static let horizontalPadding: CGFloat = 15
        static let profileSize: CGFloat = 18
        static let spacing: CGFloat = 6
    }
    private weak var delegate: VoteOptionControlDelegate?
    private var configuration: Configuration?
    private let base = VoteUI.stack(axis: .horizontal, spacing: Layout.spacing).then {
        $0.alignment = .center
        $0.isUserInteractionEnabled = false
    }
    private let fill = UIView().then {
        $0.clipsToBounds = true
        $0.isUserInteractionEnabled = false
    }
    private let foreground = VoteUI.stack(axis: .horizontal, spacing: Layout.spacing).then {
        $0.alignment = .center
        $0.isUserInteractionEnabled = false
    }
    private let labels = [BNText("", style: .s4sb), BNText("", style: .s4sb)]
    private let percentages = [BNText("", style: .s4sb), BNText("", style: .s4sb)]
    private let profiles = (0..<2).map { _ in
        UIImageView().then {
            $0.layer.cornerRadius = Layout.profileSize / 2
            $0.clipsToBounds = true
            $0.contentMode = .scaleAspectFill
        }
    }
    private var fillWidth: Constraint?
    private var animator: UIViewPropertyAnimator?
    private var fraction: CGFloat = 0
    private var previousWidth: CGFloat = 0

    init() {
        super.init(frame: .zero)
        setupUI()
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        backgroundColor = ColorPalette.gray0
        layer.cornerRadius = Layout.cornerRadius
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray300.cgColor
        clipsToBounds = true
        [base, foreground].enumerated().forEach { index, stack in
            stack.addArrangedSubview(labels[index])
            stack.addArrangedSubview(UIView())
            profiles[index].snp.makeConstraints {
                $0.size.equalTo(Layout.profileSize).priority(999)
            }
            stack.addArrangedSubview(profiles[index])
            stack.addArrangedSubview(percentages[index])
        }
        addSubview(base)
        addSubview(fill)
        fill.addSubview(foreground)
        base.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 0, left: Layout.horizontalPadding, bottom: 0, right: Layout.horizontalPadding))
        }
        fill.snp.makeConstraints {
            $0.top.leading.bottom.equalToSuperview()
            fillWidth = $0.width.equalTo(0).constraint
        }
        foreground.snp.makeConstraints {
            $0.top.bottom.equalToSuperview()
            $0.leading.equalToSuperview().offset(Layout.horizontalPadding)
            $0.width.equalTo(self).offset(-2 * Layout.horizontalPadding)
        }
        snp.makeConstraints {
            $0.height.equalTo(Layout.height)
        }
        addAction { [weak self] _ in
            guard let self, let configuration else { return }
            delegate?.voteOptionControl(self, didTap: configuration.option.id)
        }
    }

    func setConfiguration(_ configuration: Configuration) {
        let previous = self.configuration
        self.configuration = configuration
        delegate = configuration.delegate
        isEnabled = configuration.isEnabled
        let option = configuration.option
        for index in 0..<2 {
            labels[index].text = option.text
            percentages[index].text = "\(configuration.percent)%"
            percentages[index].isHidden = !configuration.showResults
            profiles[index].isHidden = !configuration.showResults || !configuration.selected || option.imageURL == nil
            if previous == nil || previous?.option.imageURL != option.imageURL || previous?.selected != configuration.selected {
                profiles[index].kf.setImage(
                    with: configuration.selected ? option.imageURL.flatMap(URL.init(string:)) : nil,
                    placeholder: UIImage(systemName: "person.fill"))
            }
        }
        let baseColor = configuration.showResults && !configuration.black && !configuration.plain ? ColorPalette.gray700 : ColorPalette.gray950
        labels[0].textColor = baseColor
        percentages[0].textColor = baseColor
        labels[1].textColor = configuration.black && !configuration.plain ? ColorPalette.gray0 : baseColor
        percentages[1].textColor = labels[1].textColor
        fill.backgroundColor = configuration.plain ? ColorPalette.gray0 : (configuration.black ? ColorPalette.gray950 : ColorPalette.gray400)
        let nextFraction = configuration.showResults ? CGFloat(configuration.percent) / 100 : 0
        // Unrelated state publications must not interrupt or restart an in-flight animation.
        if previous == nil || nextFraction != fraction || previous?.showResults != configuration.showResults {
            setProgress(nextFraction, animated: configuration.animated)
        }
        accessibilityLabel = configuration.showResults ? "\(option.text), \(configuration.percent)%" : option.text
        isAccessibilityElement = true
    }

    private func setProgress(_ nextFraction: CGFloat, animated: Bool) {
        guard animated, bounds.width > 0 else {
            stopProgressAnimation()
            fraction = nextFraction
            fillWidth?.update(offset: bounds.width * fraction)
            setNeedsLayout()
            return
        }
        let displayedWidth = fill.layer.presentation()?.bounds.width ?? fill.bounds.width
        stopProgressAnimation()
        fraction = nextFraction
        UIView.performWithoutAnimation {
            fillWidth?.update(offset: displayedWidth)
            layoutIfNeeded()
        }
        fillWidth?.update(offset: bounds.width * fraction)
        let animator = UIViewPropertyAnimator(duration: Layout.animationDuration, curve: .easeInOut) { [weak self] in
            self?.layoutIfNeeded()
        }
        self.animator = animator
        animator.startAnimation()
    }

    private func stopProgressAnimation() {
        if animator?.state == .active {
            animator?.stopAnimation(true)
        }
        animator = nil
    }

    override func layoutSubviews() {
        // A normal layout pass keeps the animator's width. Only resizing changes the target.
        if bounds.width != previousWidth {
            previousWidth = bounds.width
            stopProgressAnimation()
            fillWidth?.update(offset: bounds.width * fraction)
        }
        super.layoutSubviews()
    }
}
