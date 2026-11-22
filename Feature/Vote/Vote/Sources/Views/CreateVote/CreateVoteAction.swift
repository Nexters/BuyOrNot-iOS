//
//  CreateVoteAction.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Domain
import Foundation

public enum CreateVoteAction {
    case prepareAlbum(imageCount: Int, useAi: Bool)
    case albumPreparationFailed
    case confirmAlbum([CreateVotePhoto], useAi: Bool)
    case leaveAlbum(selectedCount: Int)
    case cancelAiWriting
    case aiDraftPhase(UUID)
    case aiDraftFinished(UUID, FeedAiDraft?)
    case viewDidLoad
    case changeTitle(String)
    case changeContents(String)
    case changeLink(String)
    case changePrice(String)
    case selectCategory(FeedCategory)
    case showCategory
    case addPhoto
    case choosePhotoSource(CreateVotePhotoSource)
    case cameraUnavailable
    case pickedPhoto(VoteImageEditResult, sourceData: Data)
    case editedPhoto(Int, VoteImageEditResult)
    case editPhoto(Int)
    case removePhoto(Int)
    case dismissPresentation
    case cancel
    case confirmCancel
    case keepWriting
    case restorePending
    case postVote
    case keyboardVisible(Bool)
    case externalNavigationRequested
}
