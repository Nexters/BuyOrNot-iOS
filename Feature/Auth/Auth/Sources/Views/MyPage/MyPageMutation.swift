//
//  MyPageMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import Domain
import Foundation

public enum MyPageMutation {
    case requestDismiss
    case none
    case setUser(User)
    case setWebURL(URL?)
    case presentSnackBar(BNSnackBarItem)
}

