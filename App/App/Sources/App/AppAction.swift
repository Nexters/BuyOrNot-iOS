//
//  AppAction.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

import Domain
import Foundation

enum AppAction {
    case viewDidLoad
    case sceneDidBecomeActive
    case reportAppOpenIfNeeded
    case splashCompleted(AuthState)
    case loginCompleted(AuthState)
    case authSessionDidExpire
    case remotePushReceived
    case remotePushTapped([AnyHashable: Any])
    case openURL(URL)
    case cancelCreateVoteExternalNavigation
    case createVotePresentationChanged(isPresented: Bool)
    case processPendingPushNavigation(isCreateVotePresented: Bool)
}
