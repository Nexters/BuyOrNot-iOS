//
//  VoteCropGeometry.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import UIKit

struct VoteCropGeometry {
    let sourceImage: UIImage
    private let minimumCropPixelLength: CGFloat = 1

    func dragAnchorFreely(
        _ handle: VoteCropHandle,
        from start: ImageCropAnchors,
        delta: CGPoint
    ) -> ImageCropAnchors {
        let minWidth = minimumNormalizedWidth
        let minHeight = minimumNormalizedHeight

        switch handle {
        case .topLeft:
            let minX = clamp(start.minX + delta.x, min: 0, max: start.maxX - minWidth)
            let minY = clamp(start.minY + delta.y, min: 0, max: start.maxY - minHeight)
            return .from(minX: minX, maxX: start.maxX, minY: minY, maxY: start.maxY)

        case .topRight:
            let maxX = clamp(start.maxX + delta.x, min: start.minX + minWidth, max: 1)
            let minY = clamp(start.minY + delta.y, min: 0, max: start.maxY - minHeight)
            return .from(minX: start.minX, maxX: maxX, minY: minY, maxY: start.maxY)

        case .bottomRight:
            let maxX = clamp(start.maxX + delta.x, min: start.minX + minWidth, max: 1)
            let maxY = clamp(start.maxY + delta.y, min: start.minY + minHeight, max: 1)
            return .from(minX: start.minX, maxX: maxX, minY: start.minY, maxY: maxY)

        case .bottomLeft:
            let minX = clamp(start.minX + delta.x, min: 0, max: start.maxX - minWidth)
            let maxY = clamp(start.maxY + delta.y, min: start.minY + minHeight, max: 1)
            return .from(minX: minX, maxX: start.maxX, minY: start.minY, maxY: maxY)
        }
    }

    func dragAnchorWithFixedRatio(
        _ handle: VoteCropHandle,
        from start: ImageCropAnchors,
        delta: CGPoint,
        fixedAspectRatio: CGFloat
    ) -> ImageCropAnchors {
        let cropBaseSize = normalizedSize(of: sourceImage)
        let imageAspectRatio = max(cropBaseSize.width / cropBaseSize.height, 0.0001)
        let normalizedAspectRatio = fixedAspectRatio / imageAspectRatio

        let opposite = oppositePoint(for: handle, in: start)
        let startHandle = anchorPoint(for: handle, in: start)

        let draggedHandle = CGPoint(
            x: startHandle.x + delta.x,
            y: startHandle.y + delta.y
        )

        let widthFromX = abs(draggedHandle.x - opposite.x)
        let widthFromY = abs(draggedHandle.y - opposite.y) * normalizedAspectRatio
        let candidateWidth = abs(delta.x) >= abs(delta.y) ? widthFromX : widthFromY

        let widthBounds = widthBounds(for: handle, opposite: opposite)
        let minWidth = max(
            minimumNormalizedWidth,
            minimumNormalizedHeight * normalizedAspectRatio
        )
        let maxWidth = max(
            min(widthBounds.maxByX, widthBounds.maxByY * normalizedAspectRatio),
            minWidth
        )

        let width = clamp(candidateWidth, min: minWidth, max: maxWidth)
        let height = width / normalizedAspectRatio

        return anchors(
            for: handle,
            opposite: opposite,
            width: width,
            height: height
        )
    }

    func widthBounds(
        for handle: VoteCropHandle,
        opposite: CGPoint
    ) -> (maxByX: CGFloat, maxByY: CGFloat) {
        switch handle {
        case .topLeft:
            return (maxByX: opposite.x, maxByY: opposite.y)
        case .topRight:
            return (maxByX: 1 - opposite.x, maxByY: opposite.y)
        case .bottomRight:
            return (maxByX: 1 - opposite.x, maxByY: 1 - opposite.y)
        case .bottomLeft:
            return (maxByX: opposite.x, maxByY: 1 - opposite.y)
        }
    }

    func anchors(
        for handle: VoteCropHandle,
        opposite: CGPoint,
        width: CGFloat,
        height: CGFloat
    ) -> ImageCropAnchors {
        switch handle {
        case .topLeft:
            return .from(
                minX: opposite.x - width,
                maxX: opposite.x,
                minY: opposite.y - height,
                maxY: opposite.y
            )
        case .topRight:
            return .from(
                minX: opposite.x,
                maxX: opposite.x + width,
                minY: opposite.y - height,
                maxY: opposite.y
            )
        case .bottomRight:
            return .from(
                minX: opposite.x,
                maxX: opposite.x + width,
                minY: opposite.y,
                maxY: opposite.y + height
            )
        case .bottomLeft:
            return .from(
                minX: opposite.x - width,
                maxX: opposite.x,
                minY: opposite.y,
                maxY: opposite.y + height
            )
        }
    }

    func oppositePoint(for handle: VoteCropHandle, in anchors: ImageCropAnchors) -> CGPoint {
        switch handle {
        case .topLeft:
            return anchors.bottomRight
        case .topRight:
            return anchors.bottomLeft
        case .bottomRight:
            return anchors.topLeft
        case .bottomLeft:
            return anchors.topRight
        }
    }

    func anchorPoint(for handle: VoteCropHandle, in anchors: ImageCropAnchors) -> CGPoint {
        switch handle {
        case .topLeft:
            return anchors.topLeft
        case .topRight:
            return anchors.topRight
        case .bottomRight:
            return anchors.bottomRight
        case .bottomLeft:
            return anchors.bottomLeft
        }
    }

    var minimumNormalizedWidth: CGFloat {
        let pixelWidth = max(pixelSize(of: sourceImage).width, 1)
        return min(1, minimumCropPixelLength / pixelWidth)
    }

    var minimumNormalizedHeight: CGFloat {
        let pixelHeight = max(pixelSize(of: sourceImage).height, 1)
        return min(1, minimumCropPixelLength / pixelHeight)
    }

    func maximumCenteredAnchors(for mode: VoteCropMode) -> ImageCropAnchors {
        guard let targetAspectRatio = mode.fixedAspectRatio else {
            return .full
        }

        let imageSize = normalizedSize(of: sourceImage)
        guard imageSize.width > 0, imageSize.height > 0 else {
            return .full
        }

        let imageAspectRatio = imageSize.width / imageSize.height
        guard imageAspectRatio > 0 else { return .full }

        let normalizedAspectRatio = targetAspectRatio / imageAspectRatio
        let cropWidth: CGFloat
        let cropHeight: CGFloat

        if normalizedAspectRatio >= 1 {
            cropWidth = 1
            cropHeight = max(min(1 / normalizedAspectRatio, 1), 0)
        } else {
            cropWidth = max(min(normalizedAspectRatio, 1), 0)
            cropHeight = 1
        }

        let originX = (1 - cropWidth) / 2
        let originY = (1 - cropHeight) / 2

        return ImageCropAnchors.from(
            minX: originX,
            maxX: originX + cropWidth,
            minY: originY,
            maxY: originY + cropHeight
        )
    }


    func normalizedSize(of image: UIImage) -> CGSize { image.size }
    func pixelSize(of image: UIImage) -> CGSize {
        if let cgImage = image.cgImage { return CGSize(width: cgImage.width, height: cgImage.height) }
        return CGSize(width: max(image.size.width * image.scale, 1), height: max(image.size.height * image.scale, 1))
    }
    func clamp(_ value: CGFloat, min lower: CGFloat, max upper: CGFloat) -> CGFloat { Swift.max(lower, Swift.min(upper, value)) }
}
