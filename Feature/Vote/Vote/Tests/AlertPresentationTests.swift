//
//  AlertPresentationTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/10.
//

import Core
import DesignSystem
import UIKit
import XCTest

@MainActor
final class AlertPresentationTests: XCTestCase {
    private enum Action: Equatable {
        case update
    }

    func testPersistentUpdateButtonDispatchesActionOnRepeatedTapsWithoutDismissal() throws {
        var receivedActions: [Action] = []
        var dismissalCount = 0
        let view = BNAlertView(
            config: AlertConfig<Action>(
                isEnableDismiss: false,
                buttons: [AlertButtonConfig(text: "업데이트", role: .primary, action: .update, dismissOnTap: false)]
            ),
            onAction: { receivedActions.append($0) },
            dismissHandler: { dismissalCount += 1 }
        )
        let button = try XCTUnwrap(descendants(of: view).compactMap { $0 as? BNButton }.first)
        let background = try XCTUnwrap(view.subviews.compactMap { $0 as? UIControl }.first)

        button.sendActions(for: .touchUpInside)
        background.sendActions(for: .touchUpInside)
        button.sendActions(for: .touchUpInside)

        XCTAssertEqual(receivedActions, [.update, .update])
        XCTAssertEqual(dismissalCount, 0)
    }

    func testDefaultButtonDismissesBeforeDispatchingAction() throws {
        var events: [String] = []
        let view = BNAlertView(
            config: AlertConfig<Action>(
                buttons: [AlertButtonConfig(text: "업데이트", role: .primary, action: .update)]
            ),
            onAction: { _ in events.append("action") },
            dismissHandler: { events.append("dismiss") }
        )
        let button = try XCTUnwrap(descendants(of: view).compactMap { $0 as? BNButton }.first)

        button.sendActions(for: .touchUpInside)

        XCTAssertEqual(events, ["dismiss", "action"])
    }

    func testCancelButtonDismissesWithoutDispatchingAction() throws {
        var receivedActions: [Action] = []
        var dismissalCount = 0
        let view = BNAlertView(
            config: AlertConfig<Action>(buttons: [.cancel]),
            onAction: { receivedActions.append($0) },
            dismissHandler: { dismissalCount += 1 }
        )
        let button = try XCTUnwrap(descendants(of: view).compactMap { $0 as? BNButton }.first)

        button.sendActions(for: .touchUpInside)

        XCTAssertTrue(receivedActions.isEmpty)
        XCTAssertEqual(dismissalCount, 1)
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }
}
