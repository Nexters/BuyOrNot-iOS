//
//  AppMutation.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

enum AppMutation {
    case none
    case setDestination(AppDestination)
    case setAwaitingCreateVoteDismissForPush(Bool)
    case setIsReportingAppOpen(Bool)
    case setAppOpenReportState(hasReported: Bool, isReporting: Bool)
    case resolveInitialAppDestinationIfNeeded
    case route(AppPushDestination)
    case requestCreateVoteDismiss(AppPushDestination)
    case clearPendingPushNavigation
}
