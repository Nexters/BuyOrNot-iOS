//
//  FeedDetailState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

public struct FeedDetailState {
    public var phase: VoteLoadingPhase = .loading
    public var feed: VoteFeedData?
    public var snackBarEvent = VoteSnackBarEvent()
    public var dismissEventID = 0
}
