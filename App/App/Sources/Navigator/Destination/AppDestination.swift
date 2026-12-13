//
//  AppDestination.swift
//  App
//
//  Created by 이조은 on 2/14/26.
//

enum AppDestination: Equatable, Destination {
    case splash
    case login
    case main

    var transitionStyle: DestinationTransitionStyle {
        switch self {
        case .splash:
                .rootReplace(animation: .none)
        case .login, .main:
                .rootReplace(animation: .easeInOut(duration: 0.3))
        }
    }
}
