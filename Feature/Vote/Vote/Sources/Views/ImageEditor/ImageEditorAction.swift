//
//  ImageEditorAction.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import UIKit

public enum ImageEditorAction {
    case back
    case done
    case enterCrop
    case selectCropMode(VoteCropMode)
    case rotateLeft
    case dragHandle(VoteCropHandle, translation: CGSize, imageSize: CGSize)
    case moveCrop(translation: CGSize, imageSize: CGSize)
    case endDrag
}
