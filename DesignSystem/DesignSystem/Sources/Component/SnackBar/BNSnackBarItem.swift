//
//  BNSnackBarItem.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import UIKit

struct BNSnackBarIconConfig {
    let icon: BNImageAsset
    let color: UIColor

    init(
        icon: BNImageAsset,
        color: UIColor,
    ) {
        self.icon = icon
        self.color = color
    }
}

public struct BNSnackBarItem {
    let text: String
    let iconConfig: BNSnackBarIconConfig?
    public let duration: Duration
    let imageURL: String?
    let actionTitle: String?
    let actionID: Int?
    
    public init(
        text: String,
        icon: BNImageAsset? = nil,
        color: UIColor? = nil,
        duration: Duration = .seconds(5),
        imageURL: String? = nil,
        actionTitle: String? = nil,
        actionID: Int? = nil
    ) {
        self.text = text
        self.imageURL = imageURL
        self.actionTitle = actionTitle
        self.actionID = actionID
        self.duration = max(duration, .zero)
        if let icon, let color {
            self.iconConfig = BNSnackBarIconConfig(
                icon: icon,
                color: color
            )
        } else {
            self.iconConfig = nil
        }
    }
    
    static let empty: Self = .init(
        text: "",
    )
}
