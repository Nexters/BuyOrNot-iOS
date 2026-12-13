//
//  FullScreenImageReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor

public final class FullScreenImageReactor: BaseReactor<FullScreenImageAction, FullScreenImageMutation, FullScreenImageState> {
    public init(imageURLs: [String], initialIndex: Int = 0) {
        super.init(initialState: FullScreenImageState(imageURLs: imageURLs, currentIndex: min(max(initialIndex, 0), max(imageURLs.count - 1, 0))))
    }
    public override func mutate(action: FullScreenImageAction) -> AnyPublisher<FullScreenImageMutation, Never> {
        switch action {
        case .selectPage(let index): return Just(.selectPage(index)).eraseToAnyPublisher()
        case .toggleChrome: return Just(.toggleChrome).eraseToAnyPublisher()
        case .close: return Just(.dismiss).eraseToAnyPublisher()
        }
    }
    public override func reduce(state: FullScreenImageState, mutation: FullScreenImageMutation) -> FullScreenImageState {
        var state = state
        switch mutation {
        case .selectPage(let index): if state.imageURLs.indices.contains(index) { state.currentIndex = index }
        case .toggleChrome: state.showsChrome.toggle()
        case .dismiss: state.dismissEventID += 1
        }
        return state
    }
}
