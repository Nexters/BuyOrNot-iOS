//
//  BlockedAccountsState.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Domain

public struct BlockedAccountsState {
    public var dismissEventId = 0
    public var users: [BlockedUser] = []
    public var isLoading = false
    public var unblockingUserIDs: Set<Int> = []
    public var snackBarEvent = AuthSnackBarEvent()
}

