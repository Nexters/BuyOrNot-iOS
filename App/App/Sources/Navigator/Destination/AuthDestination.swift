//
//  AuthDestination.swift
//  App
//
//  Created by 문종식 on 2/22/26.
//

enum AuthDestination: Hashable, Destination {
    case terms
    case accountSetting
    case deleteAccount
    case blockedAccounts

    var transitionStyle: DestinationTransitionStyle {
        switch self {
        case .terms, .accountSetting, .deleteAccount, .blockedAccounts:
            return .navigationPush
        }
    }
}
