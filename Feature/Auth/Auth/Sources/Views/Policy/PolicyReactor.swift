//
//  PolicyReactor.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import Foundation

public final class PolicyReactor: BaseReactor<PolicyAction, PolicyMutation, PolicyState> {
    public init() {
        super.init(initialState: PolicyState())
    }

    public override func mutate(action: PolicyAction) -> AnyPublisher<PolicyMutation, Never> {
        let mutation: PolicyMutation = switch action {
        case .didTapLeadingButton: .requestDismiss
        case .didTapMenu(let menu): .setSelectedMenu(menu)
        case .didDismissWebView:    .setSelectedMenu(nil)
        }
        return Just(mutation).eraseToAnyPublisher()
    }

    public override func reduce(state: PolicyState, mutation: PolicyMutation) -> PolicyState {
        var state = state
        switch mutation {
        case .requestDismiss:
            state.dismissEventId += 1
        case .setSelectedMenu(let menu):
            state.selectedMenu = menu
        }
        return state
    }
}
