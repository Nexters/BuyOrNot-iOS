//
//  AccountSettingState.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Core

public struct AccountSettingState {
    public var dismissEventId = 0
    public var email = ""
    public var alert: AlertConfig<AccountSettingAction>?
    public var logoutAlertEventId = 0
    public var isLoggingOut = false
    public var snackBarEvent = AuthSnackBarEvent()
}

