//
//  VoteImageProcessor.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import UIKit

enum VoteImageDataFormat { case jpeg, png }

enum VoteImageProcessor {
    static func makeInitialImage(from data: Data) -> UIImage {
        if let decoded = UIImage(data: data) {
            return normalizeOrientation(decoded)
        }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1))
        return renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
        }
    }

    static func normalizeOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else {
            return image
        }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    static func rotateLeft90(_ image: UIImage) -> UIImage {
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return normalized }
        let oriented = UIImage(
            cgImage: cgImage,
            scale: normalized.scale,
            orientation: .left
        )
        return normalizeOrientation(oriented)
    }

    static func rotateLeft(_ image: UIImage, quarterTurns: Int) -> UIImage {
        let normalizedQuarterTurns = VoteImageTransform.normalize(quarterTurns)
        guard normalizedQuarterTurns > 0 else {
            return image
        }

        var rotatedImage = image
        for _ in 0..<normalizedQuarterTurns {
            rotatedImage = rotateLeft90(rotatedImage)
        }
        return rotatedImage
    }

    static func makeWorkingImage(
        from image: UIImage,
        anchors: ImageCropAnchors?,
        minimumCropPixelLength: CGFloat
    ) -> UIImage {
        guard let anchors else {
            return image
        }
        return cropImage(
            image,
            with: anchors,
            minimumCropPixelLength: minimumCropPixelLength
        ) ?? image
    }

    static func cropImage(
        _ image: UIImage,
        with anchors: ImageCropAnchors,
        minimumCropPixelLength: CGFloat
    ) -> UIImage? {
        let normalized = normalizeOrientation(image)
        guard let cgImage = normalized.cgImage else { return nil }

        let imageWidth = CGFloat(cgImage.width)
        let imageHeight = CGFloat(cgImage.height)

        let minimumWidth = min(1, minimumCropPixelLength / max(imageWidth, 1))
        let minimumHeight = min(1, minimumCropPixelLength / max(imageHeight, 1))

        let minX = clamp(anchors.minX, min: 0, max: 1)
        let minY = clamp(anchors.minY, min: 0, max: 1)
        let width = clamp(anchors.width, min: minimumWidth, max: 1)
        let height = clamp(anchors.height, min: minimumHeight, max: 1)

        var cropRect = CGRect(
            x: minX * imageWidth,
            y: minY * imageHeight,
            width: width * imageWidth,
            height: height * imageHeight
        ).integral

        cropRect.origin.x = clamp(cropRect.origin.x, min: 0, max: imageWidth - 1)
        cropRect.origin.y = clamp(cropRect.origin.y, min: 0, max: imageHeight - 1)
        cropRect.size.width = clamp(cropRect.size.width, min: 1, max: imageWidth - cropRect.origin.x)
        cropRect.size.height = clamp(cropRect.size.height, min: 1, max: imageHeight - cropRect.origin.y)

        guard let croppedCGImage = cgImage.cropping(to: cropRect) else { return nil }
        return UIImage(cgImage: croppedCGImage, scale: normalized.scale, orientation: .up)
    }

    static func detectImageDataFormat(_ data: Data) -> VoteImageDataFormat {
        let bytes = [UInt8](data.prefix(8))
        let isPNG = bytes.count >= 4
            && bytes[0] == 0x89
            && bytes[1] == 0x50
            && bytes[2] == 0x4E
            && bytes[3] == 0x47
        return isPNG ? .png : .jpeg
    }

    static func clamp(_ value: CGFloat, min lower: CGFloat, max upper: CGFloat) -> CGFloat {
        max(lower, min(upper, value))
    }
}
