//
//  LoginAction.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Foundation

public enum LoginAction {
    case didTapLogin(LoginType)
    case didOpenURL(URL)
    case didTapPolicyURL(URL)
    case didDismissWebView
}
