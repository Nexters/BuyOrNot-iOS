//
//  ImageEditorReactor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor
import UIKit

public final class ImageEditorReactor: BaseReactor<ImageEditorAction, ImageEditorMutation, ImageEditorState> {
    private var dragStart: ImageCropAnchors?

    public init(sourceData: Data, transform: VoteImageTransform = VoteImageTransform(), lockedCropMode: VoteCropMode? = nil) {
        super.init(initialState: ImageEditorState(sourceData: sourceData, transform: transform, lockedCropMode: lockedCropMode))
    }

    public override func mutate(action: ImageEditorAction) -> AnyPublisher<ImageEditorMutation, Never> {
        let state = currentState
        let geometry = VoteCropGeometry(sourceImage: state.sourceImage)
        let anchors = ImageCropAnchors.from(minX: state.editingCropRect.minX, maxX: state.editingCropRect.maxX, minY: state.editingCropRect.minY, maxY: state.editingCropRect.maxY)
        let mutation: ImageEditorMutation
        switch action {
        case .back:
            dragStart = nil
            mutation = state.lockedCropMode == nil && state.isCropping ? .cancelCrop : .dismiss
        case .done:
            guard !state.isRotationAnimating else { return Empty().eraseToAnyPublisher() }
            dragStart = nil
            if state.lockedCropMode != nil {
                let transform = VoteImageTransform(rotationQuarterTurns: state.transform.rotationQuarterTurns, cropRect: state.editingCropRect)
                let image = VoteImageProcessor.makeWorkingImage(from: state.sourceImage, anchors: transform.anchors, minimumCropPixelLength: 1)
                guard let data = image.jpegData(compressionQuality: 0.9) else { return Empty().eraseToAnyPublisher() }
                mutation = .setResult(VoteImageEditResult(image: image, data: data, transform: transform))
            } else if state.isCropping { mutation = .commitCrop }
            else {
                let image = VoteImageProcessor.normalizeOrientation(state.workingImage)
                let data = state.format == .png ? image.pngData() : image.jpegData(compressionQuality: 0.9)
                guard let data else { return Empty().eraseToAnyPublisher() }
                mutation = .setResult(VoteImageEditResult(image: image, data: data, transform: state.transform))
            }
        case .enterCrop:
            guard state.lockedCropMode == nil else { return Empty().eraseToAnyPublisher() }
            mutation = .enterCrop
        case .selectCropMode(let mode):
            guard state.lockedCropMode == nil else { return Empty().eraseToAnyPublisher() }
            mutation = .setCropMode(mode, mode == .free ? state.editingCropRect : geometry.maximumCenteredAnchors(for: mode).nativeRect)
        case .rotateLeft:
            guard !state.isRotationAnimating else { return Empty().eraseToAnyPublisher() }
            let source = VoteImageProcessor.rotateLeft90(state.sourceImage)
            let currentAnchors = state.lockedCropMode == nil ? state.transform.anchors : anchors
            let crop = currentAnchors.map {
                ImageCropAnchors.from(minX: $0.minY, maxX: $0.maxY, minY: 1 - $0.maxX, maxY: 1 - $0.minX)
            }
            let working = VoteImageProcessor.makeWorkingImage(from: source, anchors: crop, minimumCropPixelLength: 1)
            let transform = VoteImageTransform(rotationQuarterTurns: state.transform.rotationQuarterTurns + 1, cropRect: crop?.nativeRect)
            return VoteEffect.run { () -> [ImageEditorMutation] in
                try? await Task.sleep(for: .milliseconds(200))
                return [.finishRotation(source, working, transform)]
            }.prepend(.beginRotation).eraseToAnyPublisher()
        case .dragHandle(let handle, let translation, let imageSize):
            guard imageSize.width > 0, imageSize.height > 0 else { return Empty().eraseToAnyPublisher() }
            if dragStart == nil { dragStart = anchors }
            guard let start = dragStart else { return Empty().eraseToAnyPublisher() }
            let delta = CGPoint(x: translation.width / imageSize.width, y: translation.height / imageSize.height)
            let crop: ImageCropAnchors
            if let ratio = state.selectedCropMode.fixedAspectRatio { crop = geometry.dragAnchorWithFixedRatio(handle, from: start, delta: delta, fixedAspectRatio: ratio) }
            else { crop = geometry.dragAnchorFreely(handle, from: start, delta: delta) }
            mutation = .setCropRect(crop.nativeRect)
        case .moveCrop(let translation, let imageSize):
            guard imageSize.width > 0, imageSize.height > 0 else { return Empty().eraseToAnyPublisher() }
            if dragStart == nil { dragStart = anchors }
            guard let start = dragStart else { return Empty().eraseToAnyPublisher() }
            let x = geometry.clamp(start.minX + translation.width / imageSize.width, min: 0, max: 1 - start.width)
            let y = geometry.clamp(start.minY + translation.height / imageSize.height, min: 0, max: 1 - start.height)
            mutation = .setCropRect(CGRect(x: x, y: y, width: start.width, height: start.height))
        case .endDrag:
            dragStart = nil
            return Empty().eraseToAnyPublisher()
        }
        return Just(mutation).eraseToAnyPublisher()
    }

    public override func reduce(state: ImageEditorState, mutation: ImageEditorMutation) -> ImageEditorState {
        var state = state
        switch mutation {
        case .enterCrop:
            state.isCropping = true; state.selectedCropMode = .free
            state.editingCropRect = state.transform.cropRect ?? CGRect(x: 0, y: 0, width: 1, height: 1)
        case .cancelCrop:
            state.isCropping = false; state.selectedCropMode = .free
            state.editingCropRect = state.transform.cropRect ?? CGRect(x: 0, y: 0, width: 1, height: 1)
        case .commitCrop:
            state.transform = VoteImageTransform(rotationQuarterTurns: state.transform.rotationQuarterTurns, cropRect: state.editingCropRect)
            state.workingImage = VoteImageProcessor.makeWorkingImage(from: state.sourceImage, anchors: state.transform.anchors, minimumCropPixelLength: 1)
            state.selectedCropMode = .free; state.isCropping = false
        case .setCropMode(let mode, let rect): state.selectedCropMode = mode; state.editingCropRect = rect
        case .setCropRect(let rect): state.editingCropRect = rect
        case .beginRotation: state.isRotationAnimating = true
        case .finishRotation(let source, let working, let transform):
            state.sourceImage = source; state.workingImage = working; state.transform = transform; state.isRotationAnimating = false
            if state.lockedCropMode != nil { state.editingCropRect = transform.cropRect ?? state.editingCropRect }
        case .setResult(let result): state.result = result
        case .dismiss: state.dismissEventID += 1
        }
        return state
    }
}
