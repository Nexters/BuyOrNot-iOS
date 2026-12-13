//
//  CreateVoteState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import DesignSystem
import Domain
import Foundation

public enum CreateVotePhotoSource: Equatable {
    case camera, album
}
public enum CreateVotePresentation: Equatable {
    case category, photoSource, album, camera
    case editPhoto(Int)
    case permission(CreateVotePhotoSource)
    case cancel, restore
}

public enum CreateVoteAlertAction {
    case dismiss
    case openSettings
    case confirmCancel
    case keepWriting
    case restorePending
}

public struct CreateVotePhoto {
    public let id = UUID()
    public let data: Data
    public let sourceData: Data
    public let transform: VoteImageTransform
}

public struct CreateVoteState {
    public var step: CreateVoteStep = .album
    public var aiImageCount = 0
    public var aiWritingPhase: VoteAiWritingPhase?
    public var isPosting = false
    public var title = ""
    public var contents = ""
    public var linkURL = ""
    public var price = ""
    public var category: FeedCategory?
    public var photos: [CreateVotePhoto] = []
    public var createButtonState: BNButtonState = .disabled
    public var alert: AlertConfig<CreateVoteAlertAction>?
    public var presentation: CreateVotePresentation?
    public var snackBarEvent = VoteSnackBarEvent()
    public var dismissEventID = 0
    public var focusPriceEventID = 0
    public var isKeyboardVisible = false
    public let contentsLimitCount = 100
    public let maximumPhotoCount = 3
    public var isPhotoPickerEnabled: Bool {
        photos.count < maximumPhotoCount
    }
    public var isWritingInProgress: Bool {
        !photos.isEmpty || category != nil || !linkURL.isEmpty || !price.isEmpty || !title.isEmpty || !contents.isEmpty
    }
}

public enum CreateVoteStep { case album, form }
public enum VoteAiWritingPhase { case uploading, drafting }
