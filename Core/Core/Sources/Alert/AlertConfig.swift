//
//  AlertConfig.swift
//  Core
//
//  Created by 문종식 on 2026/10/10.
//

public struct AlertConfig<Action> {
    public let title: String?
    public let message: String?
    public let isEnableDismiss: Bool
    public let buttons: [AlertButtonConfig<Action>]

    public init(
        title: String? = nil,
        message: String? = nil,
        isEnableDismiss: Bool = true,
        buttons: [AlertButtonConfig<Action>]
    ) {
        self.title = title
        self.message = message
        self.isEnableDismiss = isEnableDismiss
        self.buttons = buttons
    }
}

extension AlertConfig: Equatable where Action: Equatable {}
