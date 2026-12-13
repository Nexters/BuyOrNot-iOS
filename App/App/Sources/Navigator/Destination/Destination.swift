//
//  Destination.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

import UIKit

protocol Destination {
    var transitionStyle: DestinationTransitionStyle { get }
}

enum DestinationTransitionStyle: Hashable {
    case rootReplace(animation: DestinationTransitionAnimation)
    case navigationPush
    case present(DestinationPresentation)
}

struct DestinationPresentation: Hashable {
    let presentationStyle: DestinationPresentationStyle
    let animation: DestinationTransitionAnimation

    init(
        presentationStyle: DestinationPresentationStyle,
        animation: DestinationTransitionAnimation
    ) {
        self.presentationStyle = presentationStyle
        self.animation = animation
    }
}

enum DestinationPresentationStyle: Hashable {
    case automatic
    case pageSheet
    case formSheet
    case fullScreen
    case overFullScreen

    var modalPresentationStyle: UIModalPresentationStyle {
        switch self {
        case .automatic:
            return .automatic
        case .pageSheet:
            return .pageSheet
        case .formSheet:
            return .formSheet
        case .fullScreen:
            return .fullScreen
        case .overFullScreen:
            return .overFullScreen
        }
    }
}

enum DestinationTransitionAnimation: Hashable {
    case none
    case easeInOut(duration: TimeInterval)
    case coverVertical
    case crossDissolve
    case flipHorizontal

    var animated: Bool {
        switch self {
        case .none:
            return false
        case .easeInOut, .coverVertical, .crossDissolve, .flipHorizontal:
            return true
        }
    }

    var modalTransitionStyle: UIModalTransitionStyle {
        switch self {
        case .none, .easeInOut, .coverVertical:
            return .coverVertical
        case .crossDissolve:
            return .crossDissolve
        case .flipHorizontal:
            return .flipHorizontal
        }
    }
}
