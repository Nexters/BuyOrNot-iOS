//
//  VoteAlbumViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/11/21.
//

import AVFoundation
import Combine
import Core
import DesignSystem
import PhotosUI
import SnapKit
import UIKit

/// 최초 등록용 커스텀 앨범. 추가 사진과 재편집은 기존 편집 흐름을 사용합니다.
final class VoteAlbumViewController: UIViewController {
    private enum Layout {
        static let albumIconSize: CGFloat = 14
        static let albumIconSpacing: CGFloat = 6
    }

    private let viewModel: VoteAlbumViewModel
    private let onBack: (Int) -> Void
    private let onConfirm: ([CreateVotePhoto], Bool) -> Void
    private let onConfirmStarted: (Int, Bool) -> Void
    private let onPreparationFailed: () -> Void
    private let onCancelAi: () -> Void
    private var cancellables = Set<AnyCancellable>()
    private let albumButton = UIButton(type: .system)
    private let confirmButton = UIButton(type: .system)
    private let aiToggle = UISwitch()
    private let messageLabel = BNText("", style: .b5m, color: ColorPalette.gray0)
    private let activity = UIActivityIndicatorView(style: .medium)
    private let collectionView: UICollectionView
    private var aiOverlay: VoteAiWritingView?
    private var aiPhase: VoteAiWritingPhase?
    private var renderedState = VoteAlbumViewModel.State()
    private var messageWork: DispatchWorkItem?

    init(maximumCount: Int, onBack: @escaping (Int) -> Void, onConfirmStarted: @escaping (Int, Bool) -> Void, onPreparationFailed: @escaping () -> Void, onConfirm: @escaping ([CreateVotePhoto], Bool) -> Void, onCancelAi: @escaping () -> Void) {
        self.viewModel = VoteAlbumViewModel(maximumCount: maximumCount)
        self.onBack = onBack
        self.onConfirm = onConfirm
        self.onConfirmStarted = onConfirmStarted
        self.onPreparationFailed = onPreparationFailed
        self.onCancelAi = onCancelAi
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 0
        layout.minimumLineSpacing = 0
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        viewModel.$state.receive(on: DispatchQueue.main).sink { [weak self] in self?.render($0) }.store(in: &cancellables)
        viewModel.$message.compactMap { $0 }.receive(on: DispatchQueue.main).sink { [weak self] in self?.showMessage($0) }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification).sink { [weak self] _ in
            self?.viewModel.refreshAccess()
        }.store(in: &cancellables)
        viewModel.refreshAccess()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let layout = collectionView.collectionViewLayout as? UICollectionViewFlowLayout else { return }
        let side = floor(collectionView.bounds.width / 3)
        if layout.itemSize.width != side { layout.itemSize = CGSize(width: side, height: side) }
    }

    func setAiWriting(phase: VoteAiWritingPhase?, imageCount: Int) {
        aiPhase = phase
        guard let phase else {
            aiOverlay?.removeFromSuperview()
            aiOverlay = nil
            return
        }
        if aiOverlay == nil {
            let overlay = VoteAiWritingView(imageCount: imageCount, onCancel: onCancelAi)
            aiOverlay = overlay
            view.addSubview(overlay)
            overlay.snp.makeConstraints { $0.edges.equalToSuperview() }
        }
        aiOverlay?.setPhase(phase)
    }

    func cancelPhotoLoading() { viewModel.cancelLoading() }
    var selectedCount: Int { viewModel.state.selectedIDs.count }

    private func setupUI() {
        view.backgroundColor = ColorPalette.gray0
        let top = UIView()
        let back = VoteUI.iconButton(.left, color: ColorPalette.gray950) { [weak self] in
            guard let self else { return }
            if aiPhase != nil { onCancelAi() }
            else { viewModel.cancelLoading(); onBack(viewModel.state.selectedIDs.count) }
        }
        var albumConfiguration = UIButton.Configuration.plain()
        albumConfiguration.contentInsets = .zero
        albumConfiguration.baseForegroundColor = ColorPalette.gray950
        albumConfiguration.imagePlacement = .trailing
        albumConfiguration.imagePadding = Layout.albumIconSpacing
        albumConfiguration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = BNFont.uiFont(.s2sb)
            return attributes
        }
        if let image = BNImage.image(.down) {
            let size = CGSize(width: Layout.albumIconSize, height: Layout.albumIconSize)
            albumConfiguration.image = UIGraphicsImageRenderer(size: size).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }.withRenderingMode(.alwaysTemplate)
        }
        albumButton.configuration = albumConfiguration
        albumButton.tintColor = ColorPalette.gray950
        albumButton.showsMenuAsPrimaryAction = true
        confirmButton.setTitle("확인", for: .normal)
        confirmButton.titleLabel?.font = BNFont.uiFont(.s2sb)
        confirmButton.setTitleColor(ColorPalette.gray950, for: .normal)
        confirmButton.setTitleColor(ColorPalette.gray600, for: .disabled)
        confirmButton.addAction { [weak self] _ in
            guard let self else { return }
            viewModel.confirm(started: onConfirmStarted, failed: onPreparationFailed, completion: onConfirm)
        }
        [back, albumButton, confirmButton].forEach(top.addSubview)
        back.snp.makeConstraints { $0.leading.equalToSuperview().offset(10); $0.centerY.equalToSuperview() }
        albumButton.snp.makeConstraints { $0.center.equalToSuperview(); $0.width.lessThanOrEqualToSuperview().multipliedBy(0.55) }
        confirmButton.snp.makeConstraints { $0.trailing.equalToSuperview().inset(20); $0.centerY.equalToSuperview(); $0.height.equalTo(44) }
        collectionView.backgroundColor = ColorPalette.gray0
        collectionView.register(VoteAlbumCell.self, forCellWithReuseIdentifier: VoteAlbumCell.reuseID)
        collectionView.dataSource = self
        collectionView.delegate = self
        let option = UIView()
        option.backgroundColor = ColorPalette.gray0
        option.layer.cornerRadius = 12
        option.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        option.layer.shadowColor = ColorPalette.black.cgColor
        option.layer.shadowOpacity = 0.1
        option.layer.shadowOffset = CGSize(width: 0, height: -21)
        option.layer.shadowRadius = 15
        let title = VoteUI.stack([BNImageView(.aiWriting, size: BNImageSize(width: 26, height: 20)), BNText("AI로 글쓰기", style: .t4b, color: ColorPalette.gray950)], axis: .horizontal, spacing: 4)
        title.alignment = .center
        let description = BNText("AI가 선택하신 사진을 분석해 투표 글을 작성해요.", style: .b5m, color: ColorPalette.gray700)
        description.numberOfLines = 0
        let labels = VoteUI.stack([title, description], spacing: 6)
        labels.alignment = .leading
        aiToggle.isOn = true
        aiToggle.onTintColor = ColorPalette.gray950
        aiToggle.accessibilityLabel = "AI로 글쓰기"
        aiToggle.transform = CGAffineTransform(scaleX: 0.82, y: 0.82)
        aiToggle.addAction(.valueChanged) { [weak self] _ in
            guard let self else { return }; viewModel.setUseAi(aiToggle.isOn)
        }
        [labels, aiToggle].forEach(option.addSubview)
        labels.snp.makeConstraints { $0.leading.equalToSuperview().offset(20); $0.top.bottom.equalToSuperview().inset(20); $0.trailing.lessThanOrEqualTo(aiToggle.snp.leading).offset(-16) }
        aiToggle.snp.makeConstraints { $0.centerY.equalToSuperview(); $0.trailing.equalToSuperview().inset(16) }
        [top, collectionView, option, activity, messageLabel].forEach(view.addSubview)
        top.snp.makeConstraints { $0.top.equalTo(view.safeAreaLayoutGuide); $0.leading.trailing.equalToSuperview(); $0.height.equalTo(60) }
        collectionView.snp.makeConstraints { $0.top.equalTo(top.snp.bottom); $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(option.snp.top) }
        option.snp.makeConstraints { $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(view.safeAreaLayoutGuide) }
        activity.snp.makeConstraints { $0.center.equalTo(collectionView) }
        messageLabel.backgroundColor = ColorPalette.gray950
        messageLabel.layer.cornerRadius = 10
        messageLabel.clipsToBounds = true
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.isHidden = true
        messageLabel.snp.makeConstraints { $0.leading.trailing.equalToSuperview().inset(20); $0.bottom.equalTo(option.snp.top).offset(-12); $0.height.greaterThanOrEqualTo(44) }
    }

    func render(_ state: VoteAlbumViewModel.State) {
        let previousState = renderedState
        renderedState = state
        confirmButton.isEnabled = !state.selectedIDs.isEmpty && !state.isLoading
        albumButton.isEnabled = !state.isLoading
        aiToggle.isEnabled = !state.isLoading
        collectionView.isUserInteractionEnabled = !state.isLoading
        aiToggle.isOn = state.useAi
        state.isLoading ? activity.startAnimating() : activity.stopAnimating()
        let name = state.albums.first { $0.localIdentifier == state.albumID }?.localizedTitle ?? "최근 항목"
        albumButton.setTitle(name, for: .normal)
        var actions = [UIAction(title: "최근 항목", state: state.albumID == nil ? .on : .off) { [weak self] _ in self?.viewModel.selectAlbum(nil) }]
        actions += state.albums.map { album in
            UIAction(title: album.localizedTitle ?? "앨범", state: state.albumID == album.localIdentifier ? .on : .off) { [weak self] _ in self?.viewModel.selectAlbum(album.localIdentifier) }
        }
        var menuItems: [UIMenuElement] = actions
        if state.access == .limited || state.access == .denied || state.access == .restricted {
            let title = state.access == .limited ? "사진 더 허용하기" : "사진 접근 설정"
            let permissionAction = UIAction(title: title) { [weak self] _ in
                self?.photoAccessSettings()
            }
            menuItems.append(UIMenu(options: .displayInline, children: [permissionAction]))
        }
        albumButton.menu = UIMenu(children: menuItems)
        if previousState.photos != state.photos {
            collectionView.reloadData()
        } else if previousState.selectedIDs != state.selectedIDs {
            for indexPath in collectionView.indexPathsForVisibleItems where indexPath.item > 0 {
                guard state.photos.indices.contains(indexPath.item - 1),
                      let cell = collectionView.cellForItem(at: indexPath) as? VoteAlbumCell else { continue }
                let photo = state.photos[indexPath.item - 1]
                cell.configureSelection(order: state.selectedIDs.firstIndex(of: photo.id).map { $0 + 1 })
            }
        }
    }

    private func photoAccessSettings() {
        if viewModel.state.access == .limited {
            PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: self)
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    private func showMessage(_ message: String) {
        messageWork?.cancel()
        messageLabel.text = message
        messageLabel.isHidden = false
        let work = DispatchWorkItem { [weak self] in self?.messageLabel.isHidden = true }
        messageWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    private func camera() {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { showMessage("이 기기에서는 카메라를 사용할 수 없어요."); return }
        Task { @MainActor in
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            let granted = status == .notDetermined ? await AVCaptureDevice.requestAccess(for: .video) : status == .authorized
            guard granted else {
                let alert = UIAlertController(title: "카메라 접근 권한을 허용해주세요", message: "사진 촬영을 위해 카메라 접근 권한이 필요해요.", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "닫기", style: .cancel))
                alert.addAction(UIAlertAction(title: "접근 허용하기", style: .default) { _ in
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                })
                present(alert, animated: true)
                return
            }
            let camera = UIImagePickerController()
            camera.sourceType = .camera
            camera.delegate = self
            present(camera, animated: true)
        }
    }
}

extension VoteAlbumViewController: UICollectionViewDataSource, UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { renderedState.photos.count + 1 }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: VoteAlbumCell.reuseID, for: indexPath) as! VoteAlbumCell
        if indexPath.item == 0 { cell.configureCamera() }
        else {
            let photo = renderedState.photos[indexPath.item - 1]
            cell.configure(photo, order: renderedState.selectedIDs.firstIndex(of: photo.id).map { $0 + 1 })
        }
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if indexPath.item == 0 { camera() }
        else { viewModel.toggle(renderedState.photos[indexPath.item - 1]) }
    }
}

extension VoteAlbumViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        if let image = info[.originalImage] as? UIImage { viewModel.addCapture(image) }
        picker.dismiss(animated: true)
    }
}

private final class VoteAlbumCell: UICollectionViewCell {
    static let reuseID = "VoteAlbumCell"
    private let imageView = UIImageView()
    private let badge = UILabel()
    private let camera = VoteUI.stack([BNImageView(.camera, tintColor: ColorPalette.gray600, size: BNImageSize(24)), BNText("촬영", style: .b5m, color: ColorPalette.gray700)], spacing: 6)
    private var imageRequest: PHImageRequestID?
    private var representedID: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.clipsToBounds = true
        contentView.backgroundColor = ColorPalette.gray100
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        camera.alignment = .center
        badge.font = BNFont.uiFont(.t5b)
        badge.textAlignment = .center
        badge.layer.cornerRadius = 11
        badge.layer.borderWidth = 2
        badge.layer.borderColor = ColorPalette.gray0.cgColor
        badge.clipsToBounds = true
        [imageView, camera, badge].forEach(contentView.addSubview)
        imageView.snp.makeConstraints { $0.edges.equalToSuperview().inset(0.5) }
        camera.snp.makeConstraints { $0.center.equalToSuperview() }
        badge.snp.makeConstraints { $0.top.trailing.equalToSuperview().inset(8); $0.size.equalTo(22) }
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func prepareForReuse() {
        super.prepareForReuse()
        reset()
    }

    private func reset() {
        if let imageRequest { PHImageManager.default().cancelImageRequest(imageRequest) }
        imageRequest = nil
        representedID = nil
        imageView.image = nil
    }

    func configureCamera() {
        reset()
        camera.isHidden = false
        badge.isHidden = true
        accessibilityLabel = "사진 촬영"
    }

    func configure(_ photo: VoteAlbumViewModel.Photo, order: Int?) {
        reset()
        representedID = photo.id
        camera.isHidden = true
        configureSelection(order: order)
        switch photo {
        case .captured(let photo): imageView.image = UIImage(data: photo.data)
        case .asset(let asset):
            let options = PHImageRequestOptions()
            options.isNetworkAccessAllowed = true
            let id = photo.id
            let pixels = max(bounds.width, 124) * UIScreen.main.scale
            imageRequest = PHImageManager.default().requestImage(for: asset, targetSize: CGSize(width: pixels, height: pixels), contentMode: .aspectFill, options: options) { [weak self] image, _ in
                DispatchQueue.main.async {
                    guard self?.representedID == id, let image else { return }
                    self?.imageView.image = image
                }
            }
        }
    }

    func configureSelection(order: Int?) {
        badge.isHidden = false
        badge.text = order.map(String.init)
        badge.textColor = ColorPalette.gray0
        badge.backgroundColor = order == nil ? ColorPalette.black.withAlphaComponent(0.25) : ColorPalette.gray950
        accessibilityLabel = order.map { "선택한 사진 \($0)번" } ?? "사진 선택"
        accessibilityTraits = order == nil ? .button : [.button, .selected]
    }
}
