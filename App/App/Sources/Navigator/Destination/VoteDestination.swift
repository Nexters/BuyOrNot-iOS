//
//  VoteDestination.swift
//  App
//
//  Created by 문종식 on 2/22/26.
//

enum VoteDestination: Hashable, Destination {
    case notification
    case myPage
    case feedComments(feedId: Int, focusInput: Bool)
    case feedDetail(feedId: Int)

    var transitionStyle: DestinationTransitionStyle {
        switch self {
        case .notification, .myPage, .feedDetail, .feedComments:
            return .navigationPush
        }
    }
}
