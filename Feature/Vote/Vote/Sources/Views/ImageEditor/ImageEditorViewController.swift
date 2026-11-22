//
//  ImageEditorViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import Combine
import CombineReactor
import DesignSystem
import SnapKit
import UIKit

public final class ImageEditorViewController: VoteScreenViewController, ReactorView {
    public let reactor: ImageEditorReactor
    public var cancellables = Set<AnyCancellable>()
    private let onDone: (VoteImageEditResult) -> Void
    private var didDeliverResult = false

    // MARK: - View Object
    private let canvas = VoteCropCanvas()
    private let toolbar = UIView()
    private let editTools = VoteUI.stack(axis: .horizontal, spacing: 90)
    private let cropTools = VoteUI.stack(axis: .horizontal, spacing: 16)
    private var cropLabels: [VoteCropMode: BNText] = [:]
    private var cropIcons: [VoteCropMode: UIImageView] = [:]
    private var lastDismissEventID = 0

    // MARK: - Life Cycle
    public init(reactor: ImageEditorReactor, onBack: (() -> Void)? = nil, onDone: @escaping (VoteImageEditResult) -> Void) {
        self.reactor = reactor
        self.onDone = onDone
        super.init(onBack: onBack)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    public override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    public override func viewDidLoad() { super.viewDidLoad(); setupUI(); bind(reactor: reactor) }
    public override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); navigationController?.setNavigationBarHidden(true, animated: false) }

    public func bind(reactor: ImageEditorReactor) {
        reactor.state.receive(on: DispatchQueue.main).sink { [weak self] state in
            guard let self else { return }
            canvas.update(state)
            let showsCropTools = state.isCropping && state.lockedCropMode == nil
            editTools.isHidden = showsCropTools
            cropTools.isHidden = !showsCropTools
            toolbar.snp.remakeConstraints { $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(self.view.safeAreaLayoutGuide).inset(6); $0.height.equalTo(showsCropTools ? 94.25 : 70.75) }
            cropLabels.forEach { mode, label in label.textColor = state.selectedCropMode == mode ? ColorPalette.gray0 : ColorPalette.gray700 }
            cropIcons.forEach { mode, icon in icon.tintColor = state.selectedCropMode == mode ? ColorPalette.gray0 : ColorPalette.gray700 }
            if let result = state.result, !didDeliverResult { didDeliverResult = true; onDone(result) }
            if lastDismissEventID != state.dismissEventID { lastDismissEventID = state.dismissEventID; close() }
        }.store(in: &cancellables)
    }

    private func setupUI() {
        view.backgroundColor = ColorPalette.black
        let navigationBar = UIView()
        let close = VoteUI.iconButton(.close, color: ColorPalette.gray0) { [weak self] in self?.reactor.send(.back) }
        let done = VoteUI.textButton("완료", style: .s3sb, color: ColorPalette.gray0) { [weak self] in self?.reactor.send(.done) }
        navigationBar.addSubview(close)
        navigationBar.addSubview(done)
        close.snp.makeConstraints { $0.leading.equalToSuperview().offset(10); $0.centerY.equalToSuperview().offset(-5) }
        done.snp.makeConstraints { $0.trailing.equalToSuperview().inset(20); $0.centerY.equalToSuperview() }
        for (icon, title, action) in [(BNImageAsset.crop, "자르기", ImageEditorAction.enterCrop), (.rotateLeft, "회전", .rotateLeft)] {
            if reactor.currentState.lockedCropMode != nil && icon == .crop { continue }
            let control = UIControl()
            let row = VoteUI.stack([BNImageView(icon, tintColor: ColorPalette.gray0, size: BNImageSize(18)), BNText(title, style: .s3sb, color: ColorPalette.gray0)], axis: .horizontal, spacing: 8)
            row.isUserInteractionEnabled = false
            control.addSubview(row)
            row.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)) }
            control.addAction { [weak self] _ in self?.reactor.send(action) }
            editTools.addArrangedSubview(control)
        }
        for mode in VoteCropMode.allCases {
            let control = UIControl()
            let icon = BNImageView(mode.imageAsset, tintColor: ColorPalette.gray700, size: BNImageSize(22))
            let label = BNText(mode.title, style: .s5sb, color: ColorPalette.gray700)
            let stack = VoteUI.stack([icon, label], spacing: 5)
            stack.alignment = .center
            stack.isUserInteractionEnabled = false
            control.addSubview(stack)
            stack.snp.makeConstraints { $0.edges.equalToSuperview().inset(UIEdgeInsets(top: 5.5, left: 0, bottom: 5.5, right: 0)) }
            control.snp.makeConstraints { $0.width.greaterThanOrEqualTo(37) }
            control.addAction { [weak self] _ in self?.reactor.send(.selectCropMode(mode)) }
            cropTools.addArrangedSubview(control)
            cropLabels[mode] = label; cropIcons[mode] = icon
        }
        toolbar.addSubview(editTools)
        toolbar.addSubview(cropTools)
        editTools.snp.makeConstraints { $0.center.equalToSuperview(); $0.top.bottom.equalToSuperview().inset(20).priority(.low) }
        cropTools.snp.makeConstraints { $0.center.equalToSuperview() }
        [navigationBar, canvas, toolbar].forEach(view.addSubview)
        navigationBar.snp.makeConstraints { $0.top.equalTo(view.safeAreaLayoutGuide).offset(6); $0.leading.trailing.equalToSuperview(); $0.height.equalTo(50) }
        toolbar.snp.makeConstraints { $0.leading.trailing.equalToSuperview(); $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(6); $0.height.equalTo(70.75) }
        canvas.snp.makeConstraints { $0.top.equalTo(navigationBar.snp.bottom); $0.bottom.equalTo(toolbar.snp.top); $0.leading.trailing.equalToSuperview() }
        canvas.onAction = { [weak self] in self?.reactor.send($0) }
    }
}

private final class VoteCropCanvas: UIView, UIGestureRecognizerDelegate {
    var onAction: ((ImageEditorAction) -> Void)?
    private let imageView = UIImageView()
    private let outside = CAShapeLayer()
    private let border = CAShapeLayer()
    private let handles = VoteCropHandle.allCases.map { _ in UIView() }
    private var state: ImageEditorState?
    private var imageRect = CGRect.zero
    private var cropRect = CGRect.zero
    private var wasRotating = false

    init() {
        super.init(frame: .zero)
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
        outside.fillColor = UIColor.black.withAlphaComponent(0.7).cgColor
        outside.fillRule = .evenOdd
        border.fillColor = UIColor.clear.cgColor
        border.strokeColor = UIColor.white.cgColor
        border.lineWidth = 1
        layer.addSublayer(outside)
        layer.addSublayer(border)
        for (index, handle) in handles.enumerated() {
            handle.backgroundColor = .white
            handle.layer.cornerRadius = 11
            handle.tag = index
            handle.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragHandle(_:))))
            addSubview(handle)
        }
        let pan = UIPanGestureRecognizer(target: self, action: #selector(moveCrop(_:)))
        pan.delegate = self
        addGestureRecognizer(pan)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(_ state: ImageEditorState) {
        self.state = state
        if state.isRotationAnimating && !wasRotating {
            wasRotating = true
            UIView.animate(withDuration: 0.2, delay: 0, options: .curveEaseInOut) { self.imageView.transform = CGAffineTransform(rotationAngle: -.pi / 2) }
        } else if !state.isRotationAnimating {
            wasRotating = false
            imageView.transform = .identity
            imageView.image = state.isCropping ? state.sourceImage : state.workingImage
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let state else { return }
        let image = state.isCropping ? state.sourceImage : state.workingImage
        let available = bounds.insetBy(dx: state.isCropping ? 31 : 0, dy: state.isCropping ? 11 : 0)
        let scale = min(max(available.width, 1) / max(image.size.width, 1), max(available.height, 1) / max(image.size.height, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        imageRect = CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height)
        if !state.isRotationAnimating { imageView.frame = imageRect }
        outside.isHidden = !state.isCropping
        border.isHidden = !state.isCropping
        handles.forEach { $0.isHidden = !state.isCropping }
        guard state.isCropping else { return }
        let rect = state.editingCropRect
        cropRect = CGRect(x: imageRect.minX + rect.minX * imageRect.width, y: imageRect.minY + rect.minY * imageRect.height, width: rect.width * imageRect.width, height: rect.height * imageRect.height)
        let path = UIBezierPath(rect: imageRect)
        path.append(UIBezierPath(rect: cropRect))
        outside.path = path.cgPath
        border.path = UIBezierPath(rect: cropRect).cgPath
        let points = [CGPoint(x: cropRect.minX, y: cropRect.minY), CGPoint(x: cropRect.maxX, y: cropRect.minY), CGPoint(x: cropRect.maxX, y: cropRect.maxY), CGPoint(x: cropRect.minX, y: cropRect.maxY)]
        for (handle, point) in zip(handles, points) { handle.frame = CGRect(x: point.x - 11, y: point.y - 11, width: 22, height: 22) }
    }

    @objc private func dragHandle(_ pan: UIPanGestureRecognizer) {
        guard let index = pan.view?.tag else { return }
        let delta = pan.translation(in: self)
        onAction?(.dragHandle(VoteCropHandle.allCases[index], translation: CGSize(width: delta.x, height: delta.y), imageSize: imageRect.size))
        if [.ended, .cancelled, .failed].contains(pan.state) { onAction?(.endDrag) }
    }
    @objc private func moveCrop(_ pan: UIPanGestureRecognizer) {
        let delta = pan.translation(in: self)
        onAction?(.moveCrop(translation: CGSize(width: delta.x, height: delta.y), imageSize: imageRect.size))
        if [.ended, .cancelled, .failed].contains(pan.state) { onAction?(.endDrag) }
    }
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        state?.isCropping == true && cropRect.contains(gestureRecognizer.location(in: self)) && !handles.contains { $0.frame.insetBy(dx: -5, dy: -5).contains(gestureRecognizer.location(in: self)) }
    }
}
