//
//  ImageEditorState.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import UIKit

public struct ImageEditorState {
    public var sourceImage: UIImage
    public var workingImage: UIImage
    public var transform: VoteImageTransform
    public var isCropping = false
    public var selectedCropMode: VoteCropMode = .free
    public var editingCropRect: CGRect
    public var isRotationAnimating = false
    public var result: VoteImageEditResult?
    public var dismissEventID = 0
    var format: VoteImageDataFormat

    init(sourceData: Data, transform: VoteImageTransform) {
        self.transform = transform
        sourceImage = VoteImageProcessor.rotateLeft(VoteImageProcessor.makeInitialImage(from: sourceData), quarterTurns: transform.rotationQuarterTurns)
        workingImage = VoteImageProcessor.makeWorkingImage(from: sourceImage, anchors: transform.anchors, minimumCropPixelLength: 1)
        editingCropRect = transform.cropRect ?? CGRect(x: 0, y: 0, width: 1, height: 1)
        format = VoteImageProcessor.detectImageDataFormat(sourceData)
    }
}
