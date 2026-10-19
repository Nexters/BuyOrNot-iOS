//
//  VoteImageTransform.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import DesignSystem
import UIKit

public enum VoteCropHandle: CaseIterable { case topLeft, topRight, bottomRight, bottomLeft }

public enum VoteCropMode: CaseIterable {
    case free
    case square
    case portrait3x4
    case landscape4x3
    
    var imageAsset: BNImageAsset {
        switch self {
        case .free:
            return .crop_free
        case .square:
            return .crop_square
        case .portrait3x4:
            return .crop_3_4
        case .landscape4x3:
            return .crop_4_3
        }
    }

    public var title: String {
        switch self {
        case .free:
            return "자유형태"
        case .square:
            return "1:1"
        case .portrait3x4:
            return "3:4"
        case .landscape4x3:
            return "4:3"
        }
    }

    var fixedAspectRatio: CGFloat? {
        switch self {
        case .free:
            return nil
        case .square:
            return 1
        case .portrait3x4:
            return 3.0 / 4.0
        case .landscape4x3:
            return 4.0 / 3.0
        }
    }
}


public struct VoteImageTransform: Equatable {
    public var rotationQuarterTurns: Int
    public var cropRect: CGRect?
    public init(rotationQuarterTurns: Int = 0, cropRect: CGRect? = nil) {
        self.rotationQuarterTurns = Self.normalize(rotationQuarterTurns)
        self.cropRect = cropRect == CGRect(x: 0, y: 0, width: 1, height: 1) ? nil : cropRect
    }
    static func normalize(_ turns: Int) -> Int { (turns % 4 + 4) % 4 }
    var anchors: ImageCropAnchors? {
        cropRect.map { .from(minX: $0.minX, maxX: $0.maxX, minY: $0.minY, maxY: $0.maxY) }
    }
}

public struct VoteImageEditResult {
    public let image: UIImage
    public let data: Data
    public let transform: VoteImageTransform
}

extension ImageCropAnchors {
    var nativeRect: CGRect { CGRect(x: minX, y: minY, width: width, height: height) }
}
