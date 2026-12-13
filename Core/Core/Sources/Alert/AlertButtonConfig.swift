//
//  AlertButtonConfig.swift
//  Core
//
//  Created by 문종식 on 2026/10/10.
//

public enum AlertButtonRole: Equatable {
    case primary
    case secondary
    case destructive
}

public struct AlertButtonConfig<Action> {
    public let text: String
    public let role: AlertButtonRole
    public let action: Action?
    public let dismissOnTap: Bool

    public init(
        text: String,
        role: AlertButtonRole,
        action: Action? = nil,
        dismissOnTap: Bool = true
    ) {
        self.text = text
        self.role = role
        self.action = action
        self.dismissOnTap = dismissOnTap
    }

    public static var cancel: Self {
        Self(text: "취소", role: .secondary)
    }

    public static var close: Self {
        Self(text: "닫기", role: .secondary)
    }
}

extension AlertButtonConfig: Equatable where Action: Equatable {}
