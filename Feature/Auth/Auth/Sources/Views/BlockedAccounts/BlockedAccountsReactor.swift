//
//  BlockedAccountsReactor.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import DesignSystem
import Domain

public final class BlockedAccountsReactor: BaseReactor<BlockedAccountsAction, BlockedAccountsMutation, BlockedAccountsState> {
    private let userRepository: UserRepository

    public init(userRepository: UserRepository) {
        self.userRepository = userRepository
        super.init(initialState: BlockedAccountsState())
    }

    public override func mutate(action: BlockedAccountsAction) -> AnyPublisher<BlockedAccountsMutation, Never> {
        switch action {
        case .didTapLeadingButton:
            return Just(.requestDismiss).eraseToAnyPublisher()
        case .viewWillAppear:
            guard !currentState.isLoading, currentState.unblockingUserIDs.isEmpty else {
                return Empty().eraseToAnyPublisher()
            }
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    return .setUsers(try await userRepository.getBlockedUsers())
                } catch {
                    return .fetchFailed(BNSnackBarItem(text: "차단된 사용자를 불러오지 못했어요."))
                }
            }
            .prepend(.setLoading(true))
            .eraseToAnyPublisher()
        case .didTapUnblock(let user):
            guard !currentState.isLoading,
                  !currentState.unblockingUserIDs.contains(user.userId),
                  currentState.users.contains(where: { $0.userId == user.userId }) else {
                return Empty().eraseToAnyPublisher()
            }
            return authMutation { [weak self] in
                guard let self else { return .none }
                do {
                    try await userRepository.unblockUser(userId: user.userId)
                    return .didUnblock(user)
                } catch {
                    return .unblockFailed(user.userId, BNSnackBarItem(text: "차단 해제에 실패했어요."))
                }
            }
            .prepend(.beginUnblocking(user.userId))
            .eraseToAnyPublisher()
        }
    }

    public override func reduce(state: BlockedAccountsState, mutation: BlockedAccountsMutation) -> BlockedAccountsState {
        var state = state
        switch mutation {
        case .requestDismiss:
            state.dismissEventId += 1
        case .none:
            break
        case .setLoading(let isLoading):
            state.isLoading = isLoading
        case .setUsers(let users):
            state.users = users
            state.isLoading = false
        case .fetchFailed(let item):
            state.isLoading = false
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        case .beginUnblocking(let userID):
            state.unblockingUserIDs.insert(userID)
        case .didUnblock(let user):
            state.unblockingUserIDs.remove(user.userId)
            state.users.removeAll { $0.userId == user.userId }
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = BNSnackBarItem(text: "\(user.nickname)님이 차단 해제되었어요.")
        case .unblockFailed(let userID, let item):
            state.unblockingUserIDs.remove(userID)
            state.snackBarEvent.id += 1
            state.snackBarEvent.item = item
        }
        return state
    }
}

