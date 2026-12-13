//
//  DeleteAccountState.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Core

public struct DeleteAccountState {
    public var name = ""
    public var alert: AlertConfig<DeleteAccountAction>?
    public var deleteAlertEventId = 0
    public var dismissEventId = 0
    public var isDeleting = false
    public var snackBarEvent = AuthSnackBarEvent()
}

