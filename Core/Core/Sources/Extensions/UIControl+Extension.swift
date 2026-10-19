//
//  UIControl+Extension.swift
//  Core
//
//  Created by 문종식 on 10/6/26.
//

import UIKit

public extension UIControl {
    func addAction(
        _ event: UIControl.Event = .touchUpInside,
        _ handler: @escaping (UIAction) -> Void
    ) {
        let action = UIAction { action in
            handler(action)
        }
        self.addAction(action, for: event)
    }
}
