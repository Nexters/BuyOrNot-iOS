//
//  ProfilePhotoEditorProviding.swift
//  Auth
//
//  Created by 문종식 on 2026/11/22.
//

import UIKit

/// The composition root supplies the shared 1:1 crop editor without a dependency from Auth to Vote.
@MainActor
public protocol ProfilePhotoEditorProviding {
    func editor(sourceData: Data, onCancel: @escaping () -> Void, onDone: @escaping (Data) -> Void) -> UIViewController
}
