//
//  AppProfilePhotoEditor.swift
//  App
//
//  Created by 문종식 on 2026/11/22.
//

import Auth
import UIKit
import Vote

struct AppProfilePhotoEditor: ProfilePhotoEditorProviding {
    func editor(sourceData: Data, onCancel: @escaping () -> Void, onDone: @escaping (Data) -> Void) -> UIViewController {
        ImageEditorViewController(
            reactor: ImageEditorReactor(sourceData: sourceData, lockedCropMode: .square),
            onBack: onCancel
        ) { result in
            onDone(result.data)
        }
    }
}
