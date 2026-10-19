//
//  SplashMutation.swift
//  Splash
//
//  Created by 문종식 on 2026/09/25.
//

import Core
import Foundation

public enum SplashMutation {
    case none
    case setAlert(AlertConfig<SplashAction>?)
    case requestAppStore(URL, shouldCompleteSplash: Bool)
    case clearAppStoreURL
}
