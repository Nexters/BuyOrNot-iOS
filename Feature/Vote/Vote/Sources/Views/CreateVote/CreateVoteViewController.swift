//
//  CreateVoteViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import Domain
import SnapKit
import UIKit

public final class CreateVoteViewController: VoteScreenViewController, ReactorView, BNAlertPresentable {
    public let reactor: CreateVoteReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let scrollView = UIScrollView()
    private let contentStack = VoteUI.stack()
    private let categoryLabel = BNText("카테고리 추가", style: .s3sb, color: ColorPalette.gray600)
    private let linkField = {
        let view = UITextField()
        view.font = BNFont.uiFont(.s3sb)
        view.textColor = ColorPalette.gray800
        view.tintColor = ColorPalette.gray950
        view.keyboardType = .URL
        view.autocapitalizationType = .none
        view.autocorrectionType = .no
        let placeholder = NSMutableAttributedString(string: "상품 링크", attributes: [.font: BNFont.uiFont(.s3sb), .foregroundColor: ColorPalette.gray600])
        placeholder.append(NSAttributedString(string: "(선택)", attributes: [.font: BNFont.uiFont(.s5sb), .foregroundColor: ColorPalette.gray600]))
        view.attributedPlaceholder = placeholder
        return view
    }()
    private let priceField = {
        let view = UITextField()
        view.font = BNFont.uiFont(.s3sb)
        view.textColor = ColorPalette.gray800
        view.tintColor = ColorPalette.gray950
        view.keyboardType = .numberPad
        view.attributedPlaceholder = NSAttributedString(string: "상품 가격", attributes: [.font: BNFont.uiFont(.s3sb), .foregroundColor: ColorPalette.gray600])
        return view
    }()
    private let titleField = {
        let view = UITextField()
        view.font = BNFont.uiFont(.t2b)
        view.textColor = ColorPalette.gray950
        view.tintColor = ColorPalette.gray950
        view.attributedPlaceholder = NSAttributedString(string: "제목", attributes: [.font: BNFont.uiFont(.t2b), .foregroundColor: ColorPalette.gray600])
        return view
    }()
    private let contentsTextView = {
        let view = UITextView()
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.contentInset = .zero
        view.font = BNFont.uiFont(.p2m)
        view.textColor = ColorPalette.gray950
        view.tintColor = ColorPalette.gray950
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        return view
    }()
    private let contentsPlaceholder = {
        let view = BNText("고민 이유를 자세히 적을수록 더 정확한 투표 결과를 얻을 수 있어요!", style: .p2m, color: ColorPalette.gray600)
        view.isUserInteractionEnabled = false
        view.lineBreakMode = .byWordWrapping
        if let text = view.attributedText {
            let attributedText = NSMutableAttributedString(attributedString: text)
            let paragraph =
                (text.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle
                ?? NSMutableParagraphStyle()
            paragraph.lineBreakMode = .byWordWrapping
            paragraph.lineBreakStrategy = .pushOut
            attributedText.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: attributedText.length))
            view.attributedText = attributedText
        }
        return view
    }()
    private let contentsCountLabel = BNText("0/100", style: .c1m, color: ColorPalette.gray600)
    private let photoStack = VoteUI.stack(axis: .horizontal, spacing: 8)
    private let footer = UIView()
    private let tooltip = VotePostTooltipView()
    private lazy var postButton = BNButton(text: "투표 게시!", type: .capsule, state: .enabled, width: 80) { [weak self] in
        self?.reactor.send(.postVote)
    }
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventID = 0
    private var lastDismissEventID = 0
    private var lastFocusPriceEventID = 0
    private var lastPresentation: CreateVotePresentation?
    private var renderedPhotoData: [Data] = []
    private var didRenderPhotos = false
    private lazy var albumController: VoteAlbumViewController = VoteAlbumViewController(
        maximumCount: reactor.currentState.maximumPhotoCount,
        onBack: { [weak self] count in self?.reactor.send(.leaveAlbum(selectedCount: count)) },
        onConfirmStarted: { [weak self] count, useAi in self?.reactor.send(.prepareAlbum(imageCount: count, useAi: useAi)) },
        onPreparationFailed: { [weak self] in self?.reactor.send(.albumPreparationFailed) },
        onConfirm: { [weak self] photos, useAi in self?.reactor.send(.confirmAlbum(photos, useAi: useAi)) },
        onCancelAi: { [weak self] in
            self?.albumController.cancelPhotoLoading()
            self?.reactor.send(.cancelAiWriting)
        }
    )

    // MARK: - Life Cycle
    public init(reactor: CreateVoteReactor, onBack: (() -> Void)? = nil) {
        self.reactor = reactor
        super.init(onBack: onBack)
        isModalInPresentation = true
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        addChild(albumController)
        view.addSubview(albumController.view)
        albumController.view.snp.makeConstraints { $0.edges.equalToSuperview() }
        albumController.didMove(toParent: self)
        bind(reactor: reactor)
        reactor.send(.viewDidLoad)
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reactor.send(.keyboardVisible(true))
            }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.reactor.send(.keyboardVisible(false))
            }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: .requestCreateVoteDismissForExternalNavigation).receive(on: DispatchQueue.main)
            .sink { [weak self] notification in
                guard notification.userInfo != nil else { return }
                guard let self else { return }
                if reactor.currentState.step == .album {
                    if reactor.currentState.aiWritingPhase != nil { reactor.send(.cancelAiWriting) }
                    albumController.cancelPhotoLoading()
                    reactor.send(.leaveAlbum(selectedCount: albumController.selectedCount))
                } else {
                    reactor.send(.externalNavigationRequested)
                }
            }.store(in: &cancellables)
    }
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
    }

    public func bind(reactor: CreateVoteReactor) {
        reactor.state.receive(on: DispatchQueue.main).sink { [weak self] in
            self?.render($0)
        }.store(in: &cancellables)
    }

    private func setupUI() {
        view.backgroundColor = ColorPalette.gray0
        snackBar.bind(to: snackBarManager)
        let cancel = VoteUI.textButton("취소", style: .s4sb, color: ColorPalette.gray700) { [weak self] in
            self?.reactor.send(.cancel)
        }
        let top = UIView()
        top.addSubview(cancel)
        cancel.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.top.equalToSuperview()
            $0.bottom.equalToSuperview().inset(14)
        }
        let divider = BNDivider(size: .s)
        [top, divider, scrollView, footer, snackBar].forEach(view.addSubview)
        top.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide).offset(20)
            $0.leading.trailing.equalToSuperview()
        }
        divider.snp.makeConstraints {
            $0.top.equalTo(top.snp.bottom)
            $0.leading.trailing.equalToSuperview()
        }
        footer.backgroundColor = ColorPalette.gray0
        footer.snp.makeConstraints {
            $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top).offset(-10)
            $0.leading.trailing.equalToSuperview()
            $0.height.equalTo(60)
        }
        scrollView.snp.makeConstraints {
            $0.top.equalTo(divider.snp.bottom)
            $0.leading.trailing.equalToSuperview()
            $0.bottom.equalTo(footer.snp.top)
        }
        scrollView.addSubview(contentStack)
        contentStack.snp.makeConstraints {
            $0.edges.equalTo(scrollView.contentLayoutGuide).inset(UIEdgeInsets(top: 0, left: 20, bottom: 0, right: 20))
            $0.width.equalTo(scrollView.frameLayoutGuide).offset(-40)
        }
        let categoryControl = UIControl()
        categoryControl.addSubview(categoryLabel)
        categoryLabel.setContentHuggingPriority(.required, for: .horizontal)
        categoryControl.setContentHuggingPriority(.required, for: .horizontal)
        categoryLabel.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        categoryControl.addAction { [weak self] _ in
            self?.view.endEditing(true)
            self?.reactor.send(.showCategory)
        }
        let category = VoteUI.stack(
            [
                BNText("투표 등록", style: .s3sb, color: ColorPalette.gray800), BNImageView(.right, tintColor: ColorPalette.gray600, size: BNImageSize(14)),
                categoryControl, UIView()
            ], axis: .horizontal, spacing: 8)
        category.alignment = .center
        category.arrangedSubviews[0].setContentHuggingPriority(.required, for: .horizontal)
        contentStack.addArrangedSubview(VoteUI.inset(category, UIEdgeInsets(top: 18, left: 0, bottom: 18, right: 0)))
        contentStack.addArrangedSubview(BNDivider(size: .s))
        contentStack.addArrangedSubview(fieldRow(linkField, icon: .link))
        contentStack.addArrangedSubview(BNDivider(size: .s))
        contentStack.addArrangedSubview(fieldRow(priceField, icon: .won))
        contentStack.addArrangedSubview(BNDivider(size: .s))
        contentStack.addArrangedSubview(VoteUI.inset(titleField, UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)))
        let contents = UIView()
        contents.addSubview(contentsTextView)
        contents.addSubview(contentsPlaceholder)
        contents.snp.makeConstraints {
            $0.height.equalTo(84)
        }
        contentsTextView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        contentsPlaceholder.snp.makeConstraints {
            $0.top.leading.trailing.equalToSuperview()
        }
        contentStack.addArrangedSubview(VoteUI.inset(contents, UIEdgeInsets(top: 12, left: 0, bottom: 0, right: 0)))
        contentsCountLabel.textAlignment = .right
        contentStack.addArrangedSubview(VoteUI.inset(contentsCountLabel, UIEdgeInsets(top: 10, left: 0, bottom: 10, right: 0)))
        photoStack.alignment = .top
        contentStack.addArrangedSubview(photoStack)
        contentStack.setCustomSpacing(12, after: photoStack)
        contentsTextView.delegate = self
        linkField.addAction(.editingChanged) { [weak self] _ in
            guard let self else { return }
            reactor.send(.changeLink(linkField.text ?? ""))
        }
        priceField.addAction(.editingChanged) { [weak self] _ in
            guard let self else { return }
            reactor.send(.changePrice(priceField.text ?? ""))
        }
        titleField.addAction(.editingChanged) { [weak self] _ in
            guard let self else { return }
            reactor.send(.changeTitle(titleField.text ?? ""))
        }
        footer.addSubview(postButton)
        footer.addSubview(tooltip)
        postButton.snp.makeConstraints {
            $0.trailing.equalToSuperview().inset(20)
            $0.centerY.equalToSuperview()
        }
        postButton.snp.makeConstraints {
            $0.height.equalTo(40.25)
        }
        tooltip.snp.makeConstraints {
            $0.trailing.equalTo(postButton.snp.leading).offset(-6)
            $0.centerY.equalToSuperview()
            $0.leading.greaterThanOrEqualToSuperview().offset(20)
        }
        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(footer.snp.top).offset(-10)
        }
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        scrollView.addGestureRecognizer(tap)
    }

    private func fieldRow(_ field: UITextField, icon: BNImageAsset) -> UIView {
        let row = VoteUI.stack([BNImageView(icon, tintColor: ColorPalette.gray600, size: BNImageSize(18)), field], axis: .horizontal, spacing: 6)
        row.alignment = .center
        row.snp.makeConstraints {
            $0.height.equalTo(18)
        }
        return VoteUI.inset(row, UIEdgeInsets(top: 18, left: 0, bottom: 18, right: 0))
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    private func render(_ state: CreateVoteState) {
        albumController.view.isHidden = state.step != .album
        albumController.setAiWriting(phase: state.aiWritingPhase, imageCount: state.aiImageCount)
        if titleField.text != state.title {
            titleField.text = state.title
        }
        if linkField.text != state.linkURL {
            linkField.text = state.linkURL
        }
        if priceField.text != state.price {
            priceField.text = state.price
        }
        if contentsTextView.text != state.contents {
            contentsTextView.text = state.contents
        }
        categoryLabel.text = state.category?.displayName ?? "카테고리 추가"
        categoryLabel.textColor = state.category == nil ? ColorPalette.gray600 : ColorPalette.gray800
        contentsPlaceholder.isHidden = !state.contents.isEmpty
        contentsCountLabel.text = "\(state.contents.count)/\(state.contentsLimitCount)"
        let enabled = state.createButtonState == .enabled
        postButton.isEnabled = enabled
        postButton.backgroundColor = enabled ? ColorPalette.gray950 : ColorPalette.gray300
        postButton.setTitleColor(enabled ? ColorPalette.gray0 : ColorPalette.gray700, for: .normal)
        tooltip.isHidden = !enabled || state.isKeyboardVisible
        renderPhotos(state)
        if lastSnackBarEventID != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventID = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
        if lastFocusPriceEventID != state.focusPriceEventID {
            lastFocusPriceEventID = state.focusPriceEventID
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self, view.window != nil, reactor.currentState.presentation == nil else { return }
                priceField.becomeFirstResponder()
            }
        }
        if lastPresentation != state.presentation {
            lastPresentation = state.presentation
            present(state.presentation)
        }
        if lastDismissEventID != state.dismissEventID {
            lastDismissEventID = state.dismissEventID
            view.endEditing(true)
            albumController.cancelPhotoLoading()
            close()
        }
    }

    private func renderPhotos(_ state: CreateVoteState) {
        guard !didRenderPhotos || renderedPhotoData != state.photos.map(\.data) else { return }
        didRenderPhotos = true
        renderedPhotoData = state.photos.map(\.data)
        VoteUI.clear(photoStack)
        let add = UIControl()
        add.backgroundColor = ColorPalette.gray100
        add.layer.cornerRadius = 12
        add.snp.makeConstraints {
            $0.size.equalTo(68)
        }
        let addContents = VoteUI.stack(
            [
                BNImageView(.camera, tintColor: ColorPalette.gray600, size: BNImageSize(20)),
                BNText("\(state.photos.count)/3", style: .s5sb, color: ColorPalette.gray600)
            ], spacing: 2)
        addContents.alignment = .center
        addContents.isUserInteractionEnabled = false
        add.addSubview(addContents)
        addContents.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
        add.isEnabled = state.isPhotoPickerEnabled
        add.addAction { [weak self] _ in
            self?.view.endEditing(true)
            self?.reactor.send(.addPhoto)
        }
        photoStack.addArrangedSubview(add)
        for (index, photo) in state.photos.enumerated() {
            let tile = UIControl()
            tile.layer.cornerRadius = 12
            tile.layer.borderWidth = 1
            tile.layer.borderColor = ColorPalette.gray300.cgColor
            tile.clipsToBounds = true
            tile.snp.makeConstraints {
                $0.size.equalTo(68)
            }
            let image = UIImageView(image: UIImage(data: photo.data))
            image.contentMode = .scaleAspectFill
            tile.addSubview(image)
            image.snp.makeConstraints {
                $0.edges.equalToSuperview()
            }
            tile.addAction { [weak self] _ in
                self?.view.endEditing(true)
                self?.reactor.send(.editPhoto(index))
            }
            let delete = VoteUI.iconButton(.close, color: ColorPalette.gray0, size: 10) { [weak self] in
                self?.reactor.send(.removePhoto(index))
            }
            delete.backgroundColor = ColorPalette.black.withAlphaComponent(0.4)
            delete.layer.cornerRadius = 10
            tile.addSubview(delete)
            delete.snp.remakeConstraints {
                $0.top.trailing.equalToSuperview().inset(4)
                $0.size.equalTo(20)
            }
            photoStack.addArrangedSubview(tile)
        }
        photoStack.addArrangedSubview(UIView())
    }

    private func present(_ presentation: CreateVotePresentation?) {
        guard let presentation else { return }
        view.endEditing(true)
        switch presentation {
        case .category:
            let sheet = VoteComposerSheet.category(
                selectedCategory: reactor.currentState.category,
                delegate: self,
                onCategory: { [weak self] in
                    self?.reactor.send(.selectCategory($0))
                }
            )
            if !sheet.show(on: self) {
                reactor.send(.dismissPresentation)
            }
        case .photoSource:
            let sheet = VoteComposerSheet.photoSource(
                delegate: self,
                onSource: { [weak self] source in
                    if source == .camera && !UIImagePickerController.isSourceTypeAvailable(.camera) {
                        self?.reactor.send(.cameraUnavailable)
                    } else {
                        self?.reactor.send(.choosePhotoSource(source))
                    }
                }
            )
            if !sheet.show(on: self) {
                reactor.send(.dismissPresentation)
            }
        case .album, .camera:
            let flow = VotePhotoFlowViewController(
                source: presentation == .album ? .album : .camera,
                onCancel: { [weak self] in
                    self?.dismiss(animated: true) {
                        self?.reactor.send(.dismissPresentation)
                    }
                },
                onDone: { [weak self] result, sourceData in
                    self?.dismiss(animated: true) {
                        self?.reactor.send(.pickedPhoto(result, sourceData: sourceData))
                    }
                })
            let navigation = BNNavigationController(rootViewController: flow)
            navigation.setNavigationBarHidden(true, animated: false)
            navigation.modalPresentationStyle = .fullScreen
            navigation.isModalInPresentation = true
            present(navigation, animated: true)
        case .editPhoto(let index):
            guard reactor.currentState.photos.indices.contains(index) else { return }
            let photo = reactor.currentState.photos[index]
            let editor = ImageEditorViewController(
                reactor: ImageEditorReactor(sourceData: photo.sourceData, transform: photo.transform),
                onBack: { [weak self] in
                    self?.dismiss(animated: true) {
                        self?.reactor.send(.dismissPresentation)
                    }
                }
            ) { [weak self] result in
                self?.dismiss(animated: true) {
                    self?.reactor.send(.editedPhoto(index, result))
                }
            }
            editor.modalPresentationStyle = .fullScreen
            present(editor, animated: true)
        case .permission, .cancel, .restore:
            guard let alert = reactor.currentState.alert else { return }
            showAlert(config: alert) { [weak self] action in
                switch action {
                case .dismiss: self?.reactor.send(.dismissPresentation)
                case .confirmCancel: self?.reactor.send(.confirmCancel)
                case .keepWriting: self?.reactor.send(.keepWriting)
                case .restorePending: self?.reactor.send(.restorePending)
                case .openSettings:
                    self?.reactor.send(.dismissPresentation)
                    guard let url = URL(string: UIApplication.openSettingsURLString),
                        UIApplication.shared.canOpenURL(url)
                    else { return }
                    UIApplication.shared.open(url)
                }
            }
        }
    }
}

// MARK: - UITextViewDelegate
extension CreateVoteViewController: UITextViewDelegate {
    public func textViewDidChange(_ textView: UITextView) {
        reactor.send(.changeContents(textView.text))
    }
}

// MARK: - UIGestureRecognizerDelegate
extension CreateVoteViewController: UIGestureRecognizerDelegate {
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var touched = touch.view
        while let current = touched {
            if current is UIControl || current is UITextView {
                return false
            }
            touched = current.superview
        }
        return true
    }
}

private final class VotePostTooltipView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        let row = VoteUI.stack(
            [
                BNImageView(.clock, tintColor: ColorPalette.gray700, size: BNImageSize(16)),
                BNText("투표는 48시간동안 진행돼요.", style: .p4m, color: ColorPalette.gray700)
            ], axis: .horizontal, spacing: 4)
        row.alignment = .center
        let body = VoteUI.inset(row, UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12))
        body.backgroundColor = ColorPalette.gray0
        body.layer.cornerRadius = 10
        addSubview(body)
        body.snp.makeConstraints {
            $0.top.leading.bottom.equalToSuperview()
            $0.trailing.equalToSuperview().inset(5)
        }
        layer.shadowColor = ColorPalette.fromHex("#3670DB").cgColor
        layer.shadowOpacity = 0.2
        layer.shadowRadius = 25
        layer.shadowOffset = CGSize(width: 40, height: 4)
    }
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    override func draw(_ rect: CGRect) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.maxX - 5, y: rect.midY - 5))
        path.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.midY + 5))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.close()
        ColorPalette.gray0.setFill()
        path.fill()
    }
}

extension CreateVoteViewController: BNBottomSheetDelegate {
    public func bottomSheet(_ bottomSheet: BNBottomSheetViewController, didDismissWith action: BNBottomSheetViewController.Action) {
        reactor.send(.dismissPresentation)
    }
}
