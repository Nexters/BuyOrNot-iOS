//
//  AccountSettingMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem

public enum AccountSettingMutation {
    case requestDismiss
    case none
    case setEmail(String)
    case requestLogoutConfirmation
    case setLoggingOut(Bool)
    case presentSnackBar(BNSnackBarItem)
}

