//
//  MyPageAction.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Foundation
import Domain

public enum MyPageAction {
    case didTapProfile
    case profileUpdated(User)
    case profileEditLoadFailed
    case didTapLeadingButton
    case viewWillAppear
    case didTapMenu(MyPageMenu)
    case didDismissWebView
}

