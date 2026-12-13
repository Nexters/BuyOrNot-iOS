//
//  BNAlertPresentable.swift
//  DesignSystem
//
//  Created by 문종식 on 10/4/26.
//

import Core

public protocol BNAlertPresentable {
    func showAlert<Action>(config: AlertConfig<Action>, onAction: @escaping (Action) -> Void)
}

public extension BNAlertPresentable {
    func showAlert<Action>(config: AlertConfig<Action>, onAction: @escaping (Action) -> Void) {
        Task { @MainActor in
            BNAlertWindowPresenter.shared.show(config: config, onAction: onAction)
        }
    }
}
