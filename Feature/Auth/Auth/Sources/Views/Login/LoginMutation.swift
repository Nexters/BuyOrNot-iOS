//
//  LoginMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import Foundation

public enum LoginMutation {
    case none
    case setLoading(Bool)
    case setWebURL(URL?)
    case presentErrorSnackBar(BNSnackBarItem)
}
