//
//  VotePhotoFlowViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import PhotosUI
import SnapKit
import UIKit
import UniformTypeIdentifiers

final class VotePhotoFlowViewController: UIViewController {
    private let source: CreateVotePhotoSource
    private let onCancel: () -> Void
    private let onDone: (VoteImageEditResult, Data) -> Void
    private var isLoadingPhoto = false

    // MARK: - Life Cycle
    init(source: CreateVotePhotoSource, onCancel: @escaping () -> Void, onDone: @escaping (VoteImageEditResult, Data) -> Void) {
        self.source = source
        self.onCancel = onCancel
        self.onDone = onDone
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    override func viewDidLoad() {
        super.viewDidLoad()
        let picker: UIViewController
        if source == .album {
            var config = PHPickerConfiguration(photoLibrary: .shared())
            config.filter = .images
            config.selectionLimit = 1
            let album = PHPickerViewController(configuration: config)
            album.delegate = self
            picker = album
        } else {
            let camera = UIImagePickerController()
            camera.sourceType = .camera
            camera.cameraCaptureMode = .photo
            camera.delegate = self
            picker = camera
        }
        addChild(picker)
        view.addSubview(picker.view)
        picker.view.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        picker.didMove(toParent: self)
    }

    private func edit(_ data: Data) {
        guard !data.isEmpty else { return }
        let editor = ImageEditorViewController(reactor: ImageEditorReactor(sourceData: data), onBack: onCancel) { [weak self] result in
            self?.onDone(result, data)
        }
        navigationController?.pushViewController(editor, animated: true)
    }

    private func loadPhoto(_ provider: NSItemProvider) {
        guard !isLoadingPhoto else { return }
        isLoadingPhoto = true
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
                if let data, UIImage(data: data) != nil {
                    DispatchQueue.main.async {
                        self?.isLoadingPhoto = false
                        self?.edit(data)
                    }
                } else {
                    self?.loadFallback(provider)
                }
            }
        } else {
            loadFallback(provider)
        }
    }

    private func loadFallback(_ provider: NSItemProvider) {
        guard provider.canLoadObject(ofClass: UIImage.self) else {
            DispatchQueue.main.async {
                self.isLoadingPhoto = false
            }
            return
        }
        provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            let data = (object as? UIImage)?.jpegData(compressionQuality: 0.9)
            DispatchQueue.main.async {
                self?.isLoadingPhoto = false
                if let data {
                    self?.edit(data)
                }
            }
        }
    }
}

// MARK: - PHPickerViewControllerDelegate
extension VotePhotoFlowViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        guard let result = results.first else {
            onCancel()
            return
        }
        loadPhoto(result.itemProvider)
    }
}

// MARK: - UIImagePickerControllerDelegate, UINavigationControllerDelegate
extension VotePhotoFlowViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        onCancel()
    }
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        guard let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9), !data.isEmpty else {
            onCancel()
            return
        }
        edit(data)
    }
}
