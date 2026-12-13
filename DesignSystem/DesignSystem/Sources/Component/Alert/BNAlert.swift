//
//  BNAlert.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/29.
//

import Core
import SnapKit
import UIKit

public final class BNAlertView: UIView {
    private let dismissHandler: VoidCallBack
    private let dimView = UIControl()
    private let alertView = UIStackView()

    public init<Action>(
        config: AlertConfig<Action>,
        onAction: @escaping (Action) -> Void,
        dismissHandler: @escaping VoidCallBack
    ) {
        self.dismissHandler = dismissHandler
        super.init(frame: .zero)
        setupUI(config: config, onAction: onAction)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showAnimated() {
        dimView.alpha = 0
        alertView.alpha = 0
        alertView.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)

        UIView.animate(
            withDuration: 0.2,
            delay: 0,
            options: [.curveEaseOut]
        ) {
            self.dimView.alpha = 1
            self.alertView.alpha = 1
            self.alertView.transform = .identity
        }
    }

    func dismissAnimated(completion: @escaping VoidCallBack) {
        UIView.animate(
            withDuration: 0.18,
            delay: 0,
            options: [.curveEaseIn]
        ) {
            self.dimView.alpha = 0
            self.alertView.alpha = 0
            self.alertView.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        } completion: { _ in
            completion()
        }
    }

    private func setupUI<Action>(config: AlertConfig<Action>, onAction: @escaping (Action) -> Void) {
        backgroundColor = .clear

        dimView.backgroundColor = ColorPalette.gray1000.withAlphaComponent(0.5)
        dimView.addAction { [weak self] _ in
            guard config.isEnableDismiss else { return }
            self?.dismissHandler()
        }

        alertView.axis = .vertical
        alertView.spacing = 26
        alertView.layoutMargins = UIEdgeInsets(top: 26, left: 18, bottom: 16, right: 18)
        alertView.isLayoutMarginsRelativeArrangement = true
        alertView.backgroundColor = ColorPalette.gray0
        alertView.layer.cornerRadius = 24
        alertView.layer.masksToBounds = true

        let textStack = UIStackView()
        textStack.axis = .vertical
        textStack.spacing = 10
        textStack.layoutMargins = UIEdgeInsets(top: 0, left: 6, bottom: 0, right: 6)
        textStack.isLayoutMarginsRelativeArrangement = true

        if let title = config.title {
            textStack.addArrangedSubview(BNText(title, style: .s1sb, color: ColorPalette.gray950))
        }
        if let message = config.message {
            textStack.addArrangedSubview(BNText(message, style: .b4m, color: ColorPalette.gray700))
        }
        alertView.addArrangedSubview(textStack)

        if config.buttons.isEmpty == false {
            let buttonStack = UIStackView()
            buttonStack.axis = .horizontal
            buttonStack.spacing = 10
            buttonStack.distribution = .fillEqually
            config.buttons.forEach { button in
                let alertButton = BNButton(text: button.text, type: button.role == .secondary ? .secondaryLarge : .primary, state: .enabled) { [weak self] in
                    if button.dismissOnTap {
                        self?.dismissHandler()
                    }
                    if let action = button.action {
                        onAction(action)
                    }
                }
                if button.role == .destructive {
                    alertButton.backgroundColor = ColorPalette.red100
                }
                buttonStack.addArrangedSubview(alertButton)
            }
            alertView.addArrangedSubview(buttonStack)
        }

        addSubview(dimView)
        addSubview(alertView)
        dimView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        alertView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(30)
            $0.centerY.equalToSuperview()
        }
    }
}

@MainActor
final class BNAlertWindowPresenter {
    static let shared = BNAlertWindowPresenter()

    private struct WindowRecord {
        let alertWindow: UIWindow
        weak var previousKeyWindow: UIWindow?
    }

    private var windowRecords: [WindowRecord] = []

    private init() {}

    func show<Action>(
        config: AlertConfig<Action>,
        onAction: @escaping (Action) -> Void
    ) {
        guard let windowScene = activeWindowScene else {
            return
        }

        let window = UIWindow(windowScene: windowScene)
        let previousKeyWindow = windowScene.keyWindow
        let rootViewController = UIViewController()
        rootViewController.view.backgroundColor = .clear
        window.rootViewController = rootViewController
        window.backgroundColor = .clear
        window.windowLevel = .alert + 1
        window.makeKeyAndVisible()
        windowRecords.append(
            WindowRecord(
                alertWindow: window,
                previousKeyWindow: previousKeyWindow
            )
        )

        let alertView = BNAlertView(
            config: config,
            onAction: onAction,
            dismissHandler: { [weak self, weak window] in
                guard let window else { return }
                self?.dismiss(window: window)
            }
        )

        rootViewController.view.addSubview(alertView)
        alertView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        rootViewController.view.layoutIfNeeded()
        alertView.showAnimated()
    }

    private var activeWindowScene: UIWindowScene? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
    }

    private func dismiss(window: UIWindow) {
        guard let alertView = window.rootViewController?.view.subviews.compactMap({ $0 as? BNAlertView }).first else {
            remove(window: window)
            return
        }

        alertView.dismissAnimated { [weak self, weak window] in
            guard let window else { return }
            self?.remove(window: window)
        }
    }

    private func remove(window: UIWindow) {
        let previousKeyWindow = windowRecords.first { $0.alertWindow === window }?.previousKeyWindow
        window.isHidden = true
        window.rootViewController = nil
        windowRecords.removeAll { $0.alertWindow === window }

        if windowRecords.isEmpty {
            previousKeyWindow?.makeKey()
        }
    }
}
