//
//  ImageEditorMutation.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import UIKit

public enum ImageEditorMutation {
    case enterCrop
    case cancelCrop
    case commitCrop
    case setCropMode(VoteCropMode, CGRect)
    case setCropRect(CGRect)
    case beginRotation
    case finishRotation(UIImage, UIImage, VoteImageTransform)
    case setResult(VoteImageEditResult)
    case dismiss
}
