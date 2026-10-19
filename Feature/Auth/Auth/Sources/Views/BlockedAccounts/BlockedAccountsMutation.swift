//
//  BlockedAccountsMutation.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import Domain

public enum BlockedAccountsMutation {
    case requestDismiss
    case none
    case setLoading(Bool)
    case setUsers([BlockedUser])
    case fetchFailed(BNSnackBarItem)
    case beginUnblocking(Int)
    case didUnblock(BlockedUser)
    case unblockFailed(Int, BNSnackBarItem)
}

