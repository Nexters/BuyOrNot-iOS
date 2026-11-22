//
//  ProfileEditViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/11/22.
//

import AVFoundation
import Combine
import Core
import DesignSystem
import Domain
import Kingfisher
import PhotosUI
import SnapKit
import UIKit
import UniformTypeIdentifiers

public final class ProfileEditViewController: UIViewController, BNAlertPresentable {
    private let viewModel: ProfileEditViewModel
    private let photoEditor: ProfilePhotoEditorProviding
    private let onBack: () -> Void
    private var cancellables = Set<AnyCancellable>()
    private let navigationBar = BNNavigationBar()
    private let scrollView = UIScrollView()
    private let photoButton = UIControl()
    private let profileImageView = UIImageView()
    private let nicknameField = UITextField()
    private let errorLabel = BNText("", style: .c1m, color: ColorPalette.red100)
    private let countLabel = BNText("0/10", style: .c1m, color: ColorPalette.gray700)
    private lazy var doneButton = BNButton(text: "완료", type: .primary, state: .disabled) { [weak self] in
        self?.view.endEditing(true)
        self?.viewModel.submit()
    }
    private let activity = UIActivityIndicatorView(style: .medium)
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var renderedImageData: Data?
    private var renderedImageURL: String?
    private var showingNicknameConfirmation = false
    private var popGestureWasEnabled = true
    private var loadingPhoto = false
    private var photoLoadID: UUID?

    public init(viewModel: ProfileEditViewModel, photoEditor: ProfilePhotoEditorProviding, onBack: @escaping () -> Void) {
        self.viewModel = viewModel
        self.photoEditor = photoEditor
        self.onBack = onBack
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        viewModel.$state.receive(on: DispatchQueue.main).sink { [weak self] in self?.render($0) }.store(in: &cancellables)
        viewModel.events.receive(on: DispatchQueue.main).sink { [weak self] event in
            guard let self else { return }
            switch event {
            case .message(let message): snackBarManager.addItem(BNSnackBarItem(text: message))
            case .close:
                NotificationCenter.default.post(name: .profileEditLoadDidFail, object: nil)
                close()
            case .saved(let user):
                NotificationCenter.default.post(name: .userProfileDidChange, object: user)
                close()
            }
        }.store(in: &cancellables)
        viewModel.load()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        popGestureWasEnabled = navigationController?.interactivePopGestureRecognizer?.isEnabled ?? true
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = popGestureWasEnabled
        if isMovingFromParent || isBeingDismissed { viewModel.cancelLoading() }
    }

    private func setupUI() {
        view.backgroundColor = ColorPalette.gray0
        navigationBar.setConfiguration(.init(title: "프로필 설정", titleSpacing: 4, delegate: self))
        scrollView.keyboardDismissMode = .interactive
        let content = UIView()
        profileImageView.contentMode = .scaleAspectFill
        profileImageView.clipsToBounds = true
        profileImageView.layer.cornerRadius = 60
        profileImageView.layer.borderWidth = 1.5
        profileImageView.layer.borderColor = ColorPalette.gray300.cgColor
        profileImageView.backgroundColor = ColorPalette.gray100
        profileImageView.image = BNImage.image(.profilePlaceholder)
        photoButton.accessibilityLabel = "프로필 사진 변경"
        photoButton.isAccessibilityElement = true
        photoButton.accessibilityTraits = .button
        photoButton.addAction { [weak self] _ in self?.photoSourceSheet() }
        let badge = UIView()
        badge.isUserInteractionEnabled = false
        badge.backgroundColor = ColorPalette.gray50
        badge.layer.cornerRadius = 14.5
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = ColorPalette.gray300.cgColor
        let pencil = BNImageView(.pencilFill, tintColor: ColorPalette.gray600, size: BNImageSize(18))
        badge.addSubview(pencil)
        pencil.snp.makeConstraints { $0.center.equalToSuperview() }
        photoButton.addSubview(profileImageView)
        photoButton.addSubview(badge)
        profileImageView.snp.makeConstraints { $0.edges.equalToSuperview() }
        badge.snp.makeConstraints { $0.bottom.trailing.equalToSuperview(); $0.size.equalTo(29) }
        let title = BNText("닉네임", style: .s4sb, color: ColorPalette.gray800)
        nicknameField.placeholder = "닉네임을 입력해주세요"
        nicknameField.font = BNFont.uiFont(.b4m)
        nicknameField.textColor = ColorPalette.gray950
        nicknameField.tintColor = ColorPalette.gray950
        nicknameField.autocapitalizationType = .none
        nicknameField.autocorrectionType = .no
        nicknameField.returnKeyType = .done
        nicknameField.layer.borderWidth = 1
        nicknameField.layer.cornerRadius = 8
        nicknameField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        nicknameField.leftViewMode = .always
        nicknameField.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 14, height: 1))
        nicknameField.rightViewMode = .always
        nicknameField.delegate = self
        nicknameField.accessibilityLabel = "닉네임"
        nicknameField.addAction(.editingChanged) { [weak self] _ in
            guard let self, nicknameField.markedTextRange == nil else { return }
            viewModel.changeNickname(nicknameField.text ?? "")
        }
        errorLabel.numberOfLines = 0
        countLabel.textAlignment = .right
        countLabel.setContentHuggingPriority(.required, for: .horizontal)
        countLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let help = VoteUI.stack([errorLabel, countLabel], axis: .horizontal, spacing: 8)
        help.alignment = .top
        let fields = VoteUI.stack([title, nicknameField, help], spacing: 6)
        [photoButton, fields].forEach(content.addSubview)
        photoButton.snp.makeConstraints { $0.top.equalToSuperview().offset(30); $0.centerX.equalToSuperview(); $0.size.equalTo(120) }
        fields.snp.makeConstraints { $0.top.equalTo(photoButton.snp.bottom).offset(30); $0.leading.trailing.equalToSuperview().inset(20); $0.bottom.equalToSuperview().inset(20) }
        nicknameField.snp.makeConstraints { $0.height.equalTo(44) }
        scrollView.addSubview(content)
        content.snp.makeConstraints { $0.edges.equalTo(scrollView.contentLayoutGuide); $0.width.equalTo(scrollView.frameLayoutGuide) }
        snackBar.bind(to: snackBarManager)
        activity.hidesWhenStopped = true
        [navigationBar, scrollView, doneButton, activity, snackBar].forEach(view.addSubview)
        navigationBar.snp.makeConstraints { $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide) }
        doneButton.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(20)
            $0.height.equalTo(50)
            $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top).offset(-12)
        }
        scrollView.snp.makeConstraints { $0.top.equalTo(navigationBar.snp.bottom); $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(doneButton.snp.top).offset(-12) }
        activity.snp.makeConstraints { $0.center.equalTo(photoButton) }
        snackBar.snp.makeConstraints { $0.centerX.equalToSuperview(); $0.bottom.equalTo(doneButton.snp.top).offset(-12) }
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        scrollView.addGestureRecognizer(tap)
    }

    private func render(_ state: ProfileEditViewModel.State) {
        if nicknameField.markedTextRange == nil, nicknameField.text != state.nickname { nicknameField.text = state.nickname }
        nicknameField.isEnabled = state.originalUser != nil && !state.isSaving
        photoButton.isEnabled = state.originalUser != nil && !state.isSaving && !loadingPhoto
        errorLabel.text = state.errorMessage ?? ""
        errorLabel.isHidden = state.errorMessage == nil
        countLabel.text = "\(state.nickname.count)/\(NicknamePolicy.maximumLength)"
        nicknameField.layer.borderColor = (state.errorMessage != nil ? ColorPalette.red100 : nicknameField.isFirstResponder ? ColorPalette.gray950 : ColorPalette.gray400).cgColor
        doneButton.isEnabled = state.isSubmitEnabled
        doneButton.backgroundColor = state.isSubmitEnabled ? ColorPalette.gray950 : ColorPalette.gray200
        doneButton.setTitleColor(state.isSubmitEnabled ? ColorPalette.gray0 : ColorPalette.gray600, for: .normal)
        state.isLoading || loadingPhoto ? activity.startAnimating() : activity.stopAnimating()
        isModalInPresentation = state.isSaving
        if view.window != nil { navigationController?.interactivePopGestureRecognizer?.isEnabled = popGestureWasEnabled && !state.isSaving }
        if let data = state.selectedImageData {
            if renderedImageData != data {
                renderedImageData = data
                profileImageView.kf.cancelDownloadTask()
                profileImageView.image = UIImage(data: data)
            }
        } else if renderedImageURL != state.originalUser?.profileImage {
            renderedImageURL = state.originalUser?.profileImage
            let url = renderedImageURL.flatMap { $0.isEmpty ? nil : URL(string: $0) }
            profileImageView.kf.setImage(with: url, placeholder: BNImage.image(.profilePlaceholder))
        }
        if state.isNicknameConfirmationVisible, !showingNicknameConfirmation {
            showingNicknameConfirmation = true
            showAlert(config: AlertConfig(
                title: "닉네임을 변경할까요?", message: NicknameErrorCode.cooldown.message,
                buttons: [
                    AlertButtonConfig(text: "취소", role: .secondary, action: false),
                    AlertButtonConfig(text: "변경", role: .primary, action: true)
                ]
            )) { [weak self] confirmed in
                guard let self else { return }
                showingNicknameConfirmation = false
                confirmed ? viewModel.confirmNicknameChange() : viewModel.dismissNicknameConfirmation()
            }
        }
    }

    @objc private func dismissKeyboard() { view.endEditing(true) }

    private func close() {
        view.endEditing(true)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = popGestureWasEnabled
        photoLoadID = nil
        viewModel.cancelLoading()
        onBack()
    }

    private enum PhotoSource { case camera, album }

    private func photoSourceSheet() {
        guard photoButton.isEnabled else { return }
        view.endEditing(true)
        weak var sheet: BNBottomSheetViewController?
        let select: (PhotoSource) -> Void = { [weak self] source in
            sheet?.dismissSheet { self?.selectPhotoSource(source) }
        }
        let content = ActionBottomSheetView(items: [
            ActionBottomSheetItem(item: PhotoSource.camera, icon: .camera, text: "카메라로 직접 찍기", action: select),
            ActionBottomSheetItem(item: PhotoSource.album, icon: .photoAlbum, text: "앨범에서 사진 선택", action: select)
        ])
        let controller = BNBottomSheetViewController(contentView: content)
        sheet = controller
        _ = controller.show(on: self)
    }

    private func selectPhotoSource(_ source: PhotoSource) {
        switch source {
        case .album:
            var configuration = PHPickerConfiguration()
            configuration.filter = .images
            configuration.selectionLimit = 1
            let picker = PHPickerViewController(configuration: configuration)
            picker.delegate = self
            present(picker, animated: true)
        case .camera:
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else { showMessage("이 기기에서는 카메라를 사용할 수 없어요."); return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                let status = AVCaptureDevice.authorizationStatus(for: .video)
                let allowed = status == .notDetermined ? await AVCaptureDevice.requestAccess(for: .video) : status == .authorized
                guard allowed else {
                    showAlert(config: AlertConfig(title: "카메라 접근 권한을 허용해주세요", message: "사진 촬영을 위해 카메라 접근 권한이 필요해요.", buttons: [
                        AlertButtonConfig(text: "닫기", role: .secondary, action: false),
                        AlertButtonConfig(text: "접근 허용하기", role: .primary, action: true)
                    ])) { open in
                        if open, let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                    return
                }
                let picker = UIImagePickerController()
                picker.sourceType = .camera
                picker.delegate = self
                present(picker, animated: true)
            }
        }
    }

    private func crop(_ data: Data) {
        guard !data.isEmpty, UIImage(data: data) != nil else { showMessage("사진 데이터를 불러오지 못했어요. 다시 시도해 주세요."); return }
        let editor = photoEditor.editor(sourceData: data, onCancel: { [weak self] in self?.dismiss(animated: true) }, onDone: { [weak self] data in
            self?.viewModel.selectImage(data)
            self?.dismiss(animated: true)
        })
        editor.modalPresentationStyle = .fullScreen
        present(editor, animated: true)
    }

    private func showMessage(_ text: String) { snackBarManager.addItem(BNSnackBarItem(text: text)) }
}

extension ProfileEditViewController: BNNavigationBarDelegate, UITextFieldDelegate {
    public func didTapLeadingButton() { if !viewModel.state.isSaving { close() } }
    public func textFieldShouldReturn(_ textField: UITextField) -> Bool { textField.resignFirstResponder(); return true }
    public func textFieldDidBeginEditing(_ textField: UITextField) { render(viewModel.state) }
    public func textFieldDidEndEditing(_ textField: UITextField) {
        if textField.text != viewModel.state.nickname { viewModel.changeNickname(textField.text ?? "") }
        render(viewModel.state)
    }
}

extension ProfileEditViewController: PHPickerViewControllerDelegate {
    public func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        guard let provider = results.first?.itemProvider else {
            photoLoadID = nil
            loadingPhoto = false
            render(viewModel.state)
            picker.dismiss(animated: true)
            return
        }
        guard !loadingPhoto else { return }
        let requestID = UUID()
        photoLoadID = requestID
        loadingPhoto = true
        render(viewModel.state)
        provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { [weak self] data, _ in
            DispatchQueue.main.async {
                guard let self, self.photoLoadID == requestID else { return }
                self.photoLoadID = nil
                self.loadingPhoto = false
                self.render(self.viewModel.state)
                picker.dismiss(animated: true) {
                    if let data { self.crop(data) }
                    else { self.showMessage("사진 데이터를 불러오지 못했어요. 다시 시도해 주세요.") }
                }
            }
        }
    }
}

extension ProfileEditViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    public func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }
    public func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let data = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9)
        picker.dismiss(animated: true) { [weak self] in
            if let data { self?.crop(data) }
            else { self?.showMessage("사진 데이터를 불러오지 못했어요. 다시 시도해 주세요.") }
        }
    }
}
