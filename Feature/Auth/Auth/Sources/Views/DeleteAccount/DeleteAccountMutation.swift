//
//  DeleteAccountMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem

public enum DeleteAccountMutation {
    case none
    case setName(String)
    case requestDeleteConfirmation
    case setDeleting(Bool)
    case requestDismiss
    case deletionFailed(BNSnackBarItem)
}

