//
//  AppState.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

struct AppState {
    var destination: AppDestination = .splash
    var isAwaitingCreateVoteDismissForPush = false
    var didResolveInitialAppDestination = false
    var hasReportedAppOpenOnLaunch = false
    var isReportingAppOpen = false
    var routeEvent = AppRouteEvent()
    var createVoteDismissRequestEvent = AppRouteEvent()
}

struct AppRouteEvent {
    var id = 0
    var destination: AppPushDestination?
}
