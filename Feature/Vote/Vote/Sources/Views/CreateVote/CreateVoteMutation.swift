//
//  CreateVoteMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import DesignSystem
import Domain

public enum CreateVoteMutation {
    case changeTitle(String)
    case changeContents(String)
    case changeLink(String)
    case changePrice(String)
    case selectCategory(FeedCategory)
    case addPhoto(CreateVotePhoto)
    case replacePhoto(Int, CreateVotePhoto)
    case removePhoto(Int)
    case present(CreateVotePresentation?)
    case snackBar(BNSnackBarItem)
    case restore(PendingVoteCreateInfo)
    case disablePost
    case dismiss
    case focusPrice
    case keyboardVisible(Bool)
}
