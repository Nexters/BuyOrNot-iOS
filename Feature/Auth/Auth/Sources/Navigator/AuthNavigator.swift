//
//  AuthNavigator.swift
//  Auth
//
//  Created by 문종식 on 2/21/26.
//

public protocol AuthNavigator {
    func navigateToProfileEdit()
    func navigateToTerms()
    func navigateToAccountSetting()
    func navigateToDeleteAccount()
    func navigateToBlockedAccounts()
    func navigateToLogin()
}
