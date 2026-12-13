//
//  LoginState.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import Foundation

public struct LoginState {
    public var isLoading = false
    public var webURL: URL?
    public var snackBarEvent = LoginSnackBarEvent()
}

public struct LoginSnackBarEvent {
    public var id: Int
    public var item: BNSnackBarItem?

    public init(
        id: Int = 0,
        item: BNSnackBarItem? = nil
    ) {
        self.id = id
        self.item = item
    }
}
