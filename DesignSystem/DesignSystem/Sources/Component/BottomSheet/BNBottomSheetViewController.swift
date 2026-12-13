//
//  BNBottomSheetViewController.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import Core
import SnapKit
import Then
import UIKit

@MainActor
public protocol BNBottomSheetDelegate: AnyObject {
    func bottomSheet(_ bottomSheet: BNBottomSheetViewController, didDismissWith action: BNBottomSheetViewController.Action)
}

public final class BNBottomSheetViewController: UIViewController {
    public enum Action: Equatable {
        case backgroundTap
        case drag
        case programmatic
    }

    public weak var delegate: BNBottomSheetDelegate?
    private let isEnableDismiss: Bool
    private let handleBottomSpacing: CGFloat
    private let heightRatio: CGFloat?
    private let heightInset: CGFloat
    private var didDismiss = false
    private var didAnimatePresentation = false
    private var sheetAnimator: UIViewPropertyAnimator?
    private let contentView: UIView
    private let dimView = UIControl().then {
        $0.backgroundColor = ColorPalette.gray1000.withAlphaComponent(0.5)
        $0.alpha = 0
    }
    private let sheetView = UIStackView().then {
        $0.axis = .vertical
        $0.spacing = 0
        $0.backgroundColor = ColorPalette.gray0
        $0.layer.cornerRadius = 26
        $0.layer.masksToBounds = true
    }

    public init(
        isEnableDismiss: Bool = true,
        handleBottomSpacing: CGFloat = 26,
        heightRatio: CGFloat? = nil,
        contentView: UIView,
        heightInset: CGFloat = 0,
        delegate: BNBottomSheetDelegate? = nil
    ) {
        self.isEnableDismiss = isEnableDismiss
        self.handleBottomSpacing = handleBottomSpacing
        self.heightRatio = heightRatio
        self.contentView = contentView
        self.heightInset = heightInset
        self.delegate = delegate
        super.init(nibName: nil, bundle: nil)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @discardableResult
    public static func present(
        on presentingViewController: UIViewController,
        isEnableDismiss: Bool = true,
        handleBottomSpacing: CGFloat = 26,
        heightRatio: CGFloat? = nil,
        contentView: UIView,
        heightInset: CGFloat = 0,
        delegate: BNBottomSheetDelegate? = nil
    ) -> BNBottomSheetViewController? {
        let controller = BNBottomSheetViewController(
            isEnableDismiss: isEnableDismiss,
            handleBottomSpacing: handleBottomSpacing,
            heightRatio: heightRatio,
            contentView: contentView,
            heightInset: heightInset,
            delegate: delegate
        )
        return controller.show(on: presentingViewController) ? controller : nil
    }

    /// Displays the sheet above the visible windows in the presenter's scene.
    @discardableResult
    public func show(on presentingViewController: UIViewController) -> Bool {
        guard !didDismiss, presentingViewController !== self,
            let window = presentingViewController.view.window
        else { return false }
        if let scene = window.windowScene {
            guard scene.activationState == .foregroundActive else { return false }
        } else {
            guard UIApplication.shared.applicationState == .active else { return false }
        }
        return BNBottomSheetWindowPresenter.shared.show(self, above: window)
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didAnimatePresentation, !didDismiss else { return }
        didAnimatePresentation = true
        view.layoutIfNeeded()
        sheetView.transform = CGAffineTransform(translationX: 0, y: view.bounds.height)
        dimView.alpha = 0
        animateSheet {
            self.sheetView.transform = .identity
            self.dimView.alpha = 1
        }
    }

    /// Notifies the delegate before completion, after the window has closed.
    public func dismissSheet(completion: VoidCallBack? = nil) {
        dismissSheet(action: .programmatic, completion: completion)
    }

    private func dismissSheet(action: Action, completion: VoidCallBack? = nil) {
        guard !didDismiss else { return }
        didDismiss = true
        animateSheet {
            self.sheetView.transform = CGAffineTransform(translationX: 0, y: self.view.bounds.height)
            self.dimView.alpha = 0
        } completion: { _ in
            BNBottomSheetWindowPresenter.shared.remove(self)
            self.delegate?.bottomSheet(self, didDismissWith: action)
            completion?()
        }
    }

    private func animateSheet(_ animations: @escaping () -> Void, completion: ((Bool) -> Void)? = nil) {
        // Continue from the visible position if dismissal interrupts presentation.
        let currentTransform = sheetView.layer.presentation()?.affineTransform() ?? sheetView.transform
        let currentOpacity = dimView.layer.presentation()?.opacity ?? Float(dimView.alpha)
        sheetAnimator?.stopAnimation(true)
        sheetView.transform = currentTransform
        dimView.alpha = CGFloat(currentOpacity)

        // Matches SwiftUI .spring(response: 0.3, dampingFraction: 1).
        let angularFrequency = 2 * CGFloat.pi / 0.3
        let timing = UISpringTimingParameters(
            mass: 1,
            stiffness: angularFrequency * angularFrequency,
            damping: 2 * angularFrequency,
            initialVelocity: .zero
        )
        let animator = UIViewPropertyAnimator(duration: 0.3, timingParameters: timing)
        animator.addAnimations(animations)
        animator.addCompletion { [weak self] position in
            self?.sheetAnimator = nil
            completion?(position == .end)
        }
        sheetAnimator = animator
        animator.startAnimation()
    }

    @objc private func dragSheet(_ gesture: UIPanGestureRecognizer) {
        guard !didDismiss else { return }
        let translation = max(gesture.translation(in: view).y, 0)
        if gesture.state == .changed {
            UIView.animate(
                withDuration: 0.2,
                delay: 0,
                options: [.curveLinear, .beginFromCurrentState, .allowUserInteraction]
            ) {
                self.sheetView.transform = CGAffineTransform(translationX: 0, y: translation)
            }
        }
        if [.ended, .cancelled, .failed].contains(gesture.state) {
            if gesture.state == .ended && translation > 100 {
                dismissSheet(action: .drag)
            } else {
                animateSheet { self.sheetView.transform = .identity }
            }
        }
    }

    private func setupUI() {
        view.backgroundColor = .clear

        dimView.addAction { [weak self] _ in
            guard self?.isEnableDismiss == true else { return }
            self?.dismissSheet(action: .backgroundTap)
        }

        let handleView = UIView().then {
            $0.backgroundColor = isEnableDismiss ? ColorPalette.gray400 : ColorPalette.gray0
            $0.layer.cornerRadius = 2
        }
        handleView.snp.makeConstraints {
            $0.width.equalTo(40)
            $0.height.equalTo(4)
        }

        let handleContainer = UIView()
        handleContainer.addSubview(handleView)
        handleView.snp.makeConstraints {
            $0.top.equalToSuperview().offset(10)
            $0.centerX.equalToSuperview()
            $0.bottom.equalToSuperview().inset(handleBottomSpacing)
        }

        if isEnableDismiss {
            handleContainer.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragSheet(_:))))
        }

        sheetView.addArrangedSubview(handleContainer)
        sheetView.addArrangedSubview(contentView)

        view.addSubview(dimView)
        view.addSubview(sheetView)

        dimView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        sheetView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(14)
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(20)
            if let heightRatio {
                $0.height.equalTo(view.snp.height).multipliedBy(max(0, min(heightRatio, 1))).offset(-heightInset)
            }
        }
    }
}

@MainActor
private final class BNBottomSheetWindowPresenter {
    static let shared = BNBottomSheetWindowPresenter()

    private struct WindowRecord {
        let window: UIWindow
        weak var previousKeyWindow: UIWindow?
    }

    private enum Presentation {
        static let levelOffset: CGFloat = 1
    }

    private var records: [WindowRecord] = []

    private init() {}

    func show(_ controller: BNBottomSheetViewController, above presentingWindow: UIWindow) -> Bool {
        guard controller.view.window == nil, controller.parent == nil,
            controller.presentingViewController == nil
        else { return false }
        let scene = presentingWindow.windowScene
        let windows = scene?.windows ?? ([presentingWindow] + records.map(\.window))
        let previousKeyWindow = windows.first { $0.isKeyWindow }
        let highestLevel = windows.filter { !$0.isHidden }.map(\.windowLevel).max() ?? .normal
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: presentingWindow.bounds)
        window.do {
            $0.backgroundColor = .clear
            $0.windowLevel = max(highestLevel, .alert) + Presentation.levelOffset
        }
        records.append(WindowRecord(window: window, previousKeyWindow: previousKeyWindow))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        return true
    }

    @discardableResult
    func remove(_ controller: BNBottomSheetViewController) -> Bool {
        guard let index = records.firstIndex(where: { $0.window.rootViewController === controller }) else {
            return false
        }
        let record = records.remove(at: index)
        let wasKeyWindow = record.window.isKeyWindow
        for index in records.indices where records[index].previousKeyWindow === record.window {
            records[index].previousKeyWindow = record.previousKeyWindow
        }
        record.window.isHidden = true
        record.window.rootViewController = nil
        if wasKeyWindow {
            if let previousKeyWindow = record.previousKeyWindow, !previousKeyWindow.isHidden {
                previousKeyWindow.makeKey()
            } else {
                record.window.windowScene?.windows
                    .filter { !$0.isHidden && $0 !== record.window }
                    .max { $0.windowLevel < $1.windowLevel }?.makeKey()
            }
        }
        return true
    }
}
