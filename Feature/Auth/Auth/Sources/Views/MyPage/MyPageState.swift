//
//  MyPageState.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Core
import Domain
import Foundation

public struct MyPageState {
    public var dismissEventId = 0
    public var user: User?
    public var appVersion = Bundle.main.appVersionString
    public var webURL: URL?
    public var snackBarEvent = AuthSnackBarEvent()
}

