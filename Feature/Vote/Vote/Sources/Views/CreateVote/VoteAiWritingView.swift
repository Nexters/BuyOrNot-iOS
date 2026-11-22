//
//  VoteAiWritingView.swift
//  Vote
//
//  Created by 문종식 on 2026/11/21.
//

import Core
import DesignSystem
import SnapKit
import UIKit

/// 예상 진행률은 안드로이드와 동일하게 11% → 94%까지만 표시하고 응답 시 닫습니다.
final class VoteAiWritingView: UIView {
    private enum Progress {
        static let uploading: Float = 0.11
        static let drafting: Float = 0.94
        static let writingLabel: Float = 0.55
        static let duration: TimeInterval = 15
    }
    private let label = BNText("", style: .t3b, color: ColorPalette.gray950)
    private let progress = UIProgressView(progressViewStyle: .bar)
    private let imageCount: Int
    private var phase: VoteAiWritingPhase?
    private var timer: Timer?
    private var draftingStartedAt: TimeInterval = 0

    init(imageCount: Int, onCancel: @escaping () -> Void) {
        self.imageCount = imageCount
        super.init(frame: .zero)
        backgroundColor = ColorPalette.black.withAlphaComponent(0.6)
        accessibilityViewIsModal = true
        let card = UIView()
        card.backgroundColor = ColorPalette.gray0
        card.layer.cornerRadius = 20
        let image = BNImageView(.tobongLoading, contentMode: .scaleAspectFit)
        label.textAlignment = .center
        label.text = "사진 \(imageCount)장 분석중.."
        label.numberOfLines = 1
        progress.progressTintColor = ColorPalette.gray950
        progress.trackTintColor = ColorPalette.gray300
        progress.layer.cornerRadius = 3
        progress.clipsToBounds = true
        let status = VoteUI.stack([label, progress], spacing: 16)
        let stack = VoteUI.stack([image, status], spacing: 20)
        addSubview(card)
        card.addSubview(stack)
        card.snp.makeConstraints { $0.center.equalToSuperview(); $0.size.equalTo(256) }
        stack.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview().inset(28); $0.bottom.equalToSuperview().inset(36) }
        progress.snp.makeConstraints { $0.height.equalTo(6) }
        let cancel = VoteUI.iconButton(.left, color: ColorPalette.gray0, action: onCancel)
        cancel.accessibilityLabel = "AI 글 작성 취소"
        addSubview(cancel)
        cancel.snp.makeConstraints { $0.leading.equalToSuperview().offset(10); $0.top.equalTo(safeAreaLayoutGuide).offset(10) }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { timer?.invalidate() }

    func setPhase(_ phase: VoteAiWritingPhase) {
        guard self.phase != phase else { return }
        self.phase = phase
        if phase == .uploading {
            progress.setProgress(Progress.uploading, animated: true)
        } else {
            draftingStartedAt = ProcessInfo.processInfo.systemUptime
            timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
                guard let self else { return }
                let fraction = min(1, (ProcessInfo.processInfo.systemUptime - draftingStartedAt) / Progress.duration)
                // A decelerating estimate, never an assertion that the API is complete.
                let eased = Float(1 - pow(1 - fraction, 2))
                let value = Progress.uploading + (Progress.drafting - Progress.uploading) * eased
                progress.setProgress(value, animated: false)
                label.text = value < Progress.writingLabel ? "사진 \(imageCount)장 분석중.." : "투표 글 작성중.."
                if fraction == 1 { timer?.invalidate(); timer = nil }
            }
        }
    }
}
