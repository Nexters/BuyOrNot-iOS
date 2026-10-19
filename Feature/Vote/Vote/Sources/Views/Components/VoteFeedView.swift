//
//  VoteFeedView.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import DesignSystem
import Kingfisher
import SnapKit
import Then
import UIKit

enum VoteFeedEvent {
    case delete, report, block, share, copiedLink, comments
    case vote(Int)
    case images([String], Int)
    case link(URL)
}

protocol VoteFeedViewDelegate: AnyObject {
    func feedView(_ view: VoteFeedView, didReceive event: VoteFeedEvent, feed: VoteFeedData)
}

final class VoteFeedView: UIView, UIScrollViewDelegate {
    struct Configuration {
        let data: VoteFeedData
        let showTooltip: Bool
        let showDivider: Bool
        let useThreadLayout: Bool
        let showsCommentPreview: Bool
        weak var delegate: VoteFeedViewDelegate?

        init(data: VoteFeedData, showTooltip: Bool = false, showDivider: Bool = true, useThreadLayout: Bool = true, showsCommentPreview: Bool = true, delegate: VoteFeedViewDelegate?) {
            self.data = data
            self.showTooltip = showTooltip
            self.showDivider = showDivider
            self.useThreadLayout = useThreadLayout
            self.showsCommentPreview = showsCommentPreview
            self.delegate = delegate
        }
    }
    private let stackView = VoteUI.stack()
    private let voteStackView = VoteUI.stack(spacing: 8)
    private var data: VoteFeedData?
    private var menu: FloatingContextMenu?
    private weak var delegate: VoteFeedViewDelegate?
    private var tooltipDismissed = false
    private var divider: UIView?
    private let commentFooter = BNFeedCommentFooterView()
    private let commentPreview = BNFeedCommentPreviewView()
    private let previewContainer = UIView()
    private let threadLine = VoteFeedThreadLineView()
    private var useThreadLayout = true
    private var showsCommentPreview = true
    private var contentStart: CGFloat { useThreadLayout ? 62 : 20 }

    init() {
        super.init(frame: .zero)
        setupUI()
    }

    private func setupUI() {
        addSubview(stackView)
        addSubview(threadLine)
        stackView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setConfiguration(_ configuration: Configuration) {
        let data = configuration.data
        let showTooltip = configuration.showTooltip
        let showDivider = configuration.showDivider
        let useThreadLayout = configuration.useThreadLayout
        let showsCommentPreview = configuration.showsCommentPreview
        delegate = configuration.delegate
        let previous = self.data
        let isNewFeed = previous?.id != data.id || self.useThreadLayout != useThreadLayout
        let shouldAnimate = !isNewFeed && previous?.canVote == true &&
            previous?.selectedVoteId == nil && data.selectedVoteId != nil && !data.isPeriodDone
        self.useThreadLayout = useThreadLayout
        self.showsCommentPreview = showsCommentPreview
        if isNewFeed {
            tooltipDismissed = false
            self.data = data
            buildContent(showTooltip: showTooltip, showDivider: showDivider)
        } else {
            self.data = data
            divider?.isHidden = !showDivider
        }
        renderVotes(animated: shouldAnimate)
        previewContainer.isHidden = !showsCommentPreview || data.latestComment == nil
        threadLine.isHidden = !useThreadLayout || previewContainer.isHidden
        threadLine.setNeedsLayout()
        if let preview = data.latestComment {
            commentPreview.setConfiguration(.init(profileImageURL: preview.profileImage, content: preview.content, delegate: self))
        }
        setNeedsLayout()
    }

    private func send(_ event: VoteFeedEvent) {
        guard let data else { return }
        delegate?.feedView(self, didReceive: event, feed: data)
    }

    private func buildContent(showTooltip: Bool, showDivider: Bool) {
        guard let data else { return }
        menu?.removeFromSuperview()
        menu = nil
        VoteUI.clear(stackView)
        VoteUI.clear(voteStackView)
        let profile = UIImageView()
        profile.contentMode = .scaleAspectFill
        profile.clipsToBounds = true
        profile.layer.cornerRadius = 16
        profile.snp.makeConstraints { $0.size.equalTo(32) }
        let profileLoading = UIActivityIndicatorView(style: .medium)
        profileLoading.color = ColorPalette.gray500
        profile.addSubview(profileLoading)
        profileLoading.snp.makeConstraints { $0.center.equalToSuperview() }
        profileLoading.startAnimating()
        profile.kf.setImage(with: URL(string: data.userProfileImageURL)) { result in
            if case .success = result { profileLoading.stopAnimating() }
        }
        let category = VoteUI.stack([
            BNText(data.userName, style: .b6m, color: ColorPalette.gray800),
            BNImageView(.right, tintColor: ColorPalette.gray600, size: BNImageSize(10)),
            BNText(data.category, style: .b6m, color: ColorPalette.gray800), UIView()
        ], axis: .horizontal, spacing: 4)
        category.alignment = .center
        let identity = VoteUI.stack([category, BNText(data.timeAgo, style: .b7m, color: ColorPalette.gray600)], spacing: 3)
        let header = VoteUI.stack([profile, identity], axis: .horizontal, spacing: 10)
        header.alignment = .center
        if data.canShowMenu {
            let menuButton = VoteUI.iconButton(.combined_shape, color: ColorPalette.gray500, action: { [weak self] in self?.toggleMenu() })
            menuButton.snp.remakeConstraints { $0.size.equalTo(20) }
            header.addArrangedSubview(menuButton)
        }
        stackView.addArrangedSubview(VoteUI.inset(header, UIEdgeInsets(top: 20, left: 20, bottom: 0, right: 20)))
        let text = VoteUI.stack(spacing: 6)
        if let title = data.title { text.addArrangedSubview(BNText(title, style: .s3sb, color: ColorPalette.gray950)) }
        text.addArrangedSubview(BNText(data.content, style: .p3m, color: ColorPalette.gray800))
        stackView.addArrangedSubview(VoteUI.inset(text, UIEdgeInsets(top: 16, left: contentStart + 4, bottom: 0, right: 24)))
        if !data.productImageURLs.isEmpty {
            stackView.addArrangedSubview(VoteUI.inset(makeCarousel(data, showTooltip: showTooltip), UIEdgeInsets(top: 12, left: 0, bottom: 0, right: 0)))
        }
        stackView.addArrangedSubview(VoteUI.inset(voteStackView, UIEdgeInsets(top: 12, left: contentStart, bottom: 0, right: 20)))
        previewContainer.subviews.forEach { $0.removeFromSuperview() }
        previewContainer.addSubview(commentPreview)
        commentPreview.snp.remakeConstraints {
            $0.top.equalToSuperview().offset(14)
            // A hidden arranged subview receives a required zero-height constraint.
            $0.bottom.equalToSuperview().priority(999)
            $0.leading.equalToSuperview().offset(contentStart)
            $0.trailing.equalToSuperview().inset(20)
        }
        stackView.addArrangedSubview(previewContainer)
        threadLine.snp.remakeConstraints {
            $0.leading.equalTo(profile.snp.centerX)
            $0.top.equalTo(profile.snp.bottom)
            $0.trailing.equalTo(commentPreview.snp.leading)
            $0.bottom.equalTo(commentPreview.snp.centerY)
        }
        let bottomSpacing = UIView()
        bottomSpacing.snp.makeConstraints { $0.height.equalTo(20) }
        stackView.addArrangedSubview(bottomSpacing)
        let line = BNDivider(size: .s)
        let wrapper = UIView()
        wrapper.addSubview(line)
        line.snp.makeConstraints {
            $0.top.equalToSuperview()
            $0.leading.trailing.equalToSuperview().inset(20)
            $0.bottom.equalToSuperview().priority(999)
        }
        wrapper.isHidden = !showDivider
        divider = wrapper
        stackView.addArrangedSubview(wrapper)
    }

    private func makeCarousel(_ data: VoteFeedData, showTooltip: Bool) -> UIView {
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.decelerationRate = .fast
        scroll.delegate = self
        scroll.isScrollEnabled = data.productImageURLs.count > 1
        let row = VoteUI.stack(axis: .horizontal, spacing: useThreadLayout ? 8 : 10)
        scroll.addSubview(row)
        row.snp.makeConstraints {
            $0.edges.equalTo(scroll.contentLayoutGuide).inset(UIEdgeInsets(top: 0, left: contentStart, bottom: 0, right: 20))
            $0.height.equalTo(scroll.frameLayoutGuide)
        }
        var ratio: CGFloat = 1
        if let size = data.firstImageSize, size.width > 0, size.height > 0 {
            ratio = size.width == size.height ? 1 : (size.width > size.height ? 0.8 : 1.25)
        }
        for (index, url) in data.productImageURLs.prefix(3).enumerated() {
            let tile = VoteProductImageView(url: url)
            tile.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(openImage(_:))))
            tile.tag = index
            row.addArrangedSubview(tile)
            tile.snp.makeConstraints {
                $0.width.equalTo(scroll.frameLayoutGuide).offset(-contentStart - 20)
                $0.height.equalTo(tile.snp.width).multipliedBy(ratio)
            }
            if index == 0 {
                let price = BNText(data.price, style: .h4b, color: ColorPalette.gray0)
                price.layer.shadowColor = UIColor.black.cgColor
                price.layer.shadowOpacity = 0.3
                price.layer.shadowRadius = 4
                price.layer.shadowOffset = CGSize(width: 0, height: 4)
                tile.addSubview(price)
                price.snp.makeConstraints { $0.leading.bottom.equalToSuperview().inset(16) }
                if let link = data.link, !link.isEmpty, let url = URL(string: link) {
                    let button = VoteUI.iconButton(.link, color: ColorPalette.gray0) { [weak self] in self?.send(.link(url)) }
                    button.backgroundColor = UIColor.black.withAlphaComponent(0.4)
                    button.layer.cornerRadius = 16
                    button.snp.remakeConstraints { $0.width.equalTo(40); $0.height.equalTo(32) }
                    tile.addSubview(button)
                    button.snp.makeConstraints { $0.top.trailing.equalToSuperview().inset(10) }
                    if showTooltip, !tooltipDismissed {
                        let tooltip = VoteUI.textButton("상품 링크를 확인해보세요!", style: .b5m, color: ColorPalette.gray0) { [weak self] in
                            self?.tooltipDismissed = true
                            tile.viewWithTag(100)?.removeFromSuperview()
                        }
                        let wrapped = VoteUI.inset(tooltip, UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12))
                        let tooltipColor = UIColor(red: 0.23, green: 0.24, blue: 0.24, alpha: 0.8)
                        let material = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
                        wrapped.insertSubview(material, at: 0)
                        material.snp.makeConstraints { $0.edges.equalToSuperview() }
                        let tint = UIView()
                        tint.backgroundColor = tooltipColor
                        material.contentView.addSubview(tint)
                        tint.snp.makeConstraints { $0.edges.equalToSuperview() }
                        wrapped.layer.cornerRadius = 8
                        wrapped.clipsToBounds = true
                        let arrowContainer = UIView()
                        arrowContainer.snp.makeConstraints { $0.height.equalTo(5) }
                        let arrow = UIView()
                        arrow.backgroundColor = tooltipColor
                        let triangle = UIBezierPath()
                        triangle.move(to: CGPoint(x: 5, y: 0))
                        triangle.addLine(to: CGPoint(x: 10, y: 5))
                        triangle.addLine(to: CGPoint(x: 0, y: 5))
                        triangle.close()
                        let mask = CAShapeLayer()
                        mask.path = triangle.cgPath
                        arrow.layer.mask = mask
                        arrowContainer.addSubview(arrow)
                        arrow.snp.makeConstraints { $0.top.bottom.equalToSuperview(); $0.trailing.equalToSuperview().inset(15); $0.width.equalTo(10) }
                        let bubble = VoteUI.stack([arrowContainer, wrapped])
                        bubble.tag = 100
                        tile.addSubview(bubble)
                        bubble.snp.makeConstraints { $0.trailing.equalTo(button); $0.top.equalTo(button.snp.bottom).offset(4) }
                    }
                }
            }
        }
        return scroll
    }

    func scrollViewWillEndDragging(_ scrollView: UIScrollView, withVelocity velocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        let pageWidth = scrollView.bounds.width - contentStart - 20 + (useThreadLayout ? 8 : 10)
        guard pageWidth > 0 else { return }
        let maximumOffset = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        targetContentOffset.pointee.x = min(maximumOffset, max(0, (targetContentOffset.pointee.x / pageWidth).rounded() * pageWidth))
    }

    @objc private func openImage(_ gesture: UITapGestureRecognizer) {
        guard let data, let index = gesture.view?.tag else { return }
        send(.images(Array(data.productImageURLs.prefix(3)), index))
    }

    private func toggleMenu() {
        if let menu { menu.removeFromSuperview(); self.menu = nil; return }
        guard let data else { return }
        var buttons = [FloatingContextMenuButton(text: "공유하기") { [weak self] in self?.finishMenu(.share) }]
        if data.isMine {
            buttons.append(FloatingContextMenuButton(text: "삭제하기") { [weak self] in self?.finishMenu(.delete) })
        } else {
            buttons.append(FloatingContextMenuButton(text: "신고하기") { [weak self] in self?.finishMenu(.report) })
            buttons.append(FloatingContextMenuButton(text: "차단하기") { [weak self] in self?.finishMenu(.block) })
        }
        let menu = FloatingContextMenu(menuButtons: buttons)
        self.menu = menu
        addSubview(menu)
        menu.snp.makeConstraints { $0.top.equalToSuperview().offset(50); $0.trailing.equalToSuperview().inset(20) }
    }

    private func finishMenu(_ event: VoteFeedEvent) {
        menu?.removeFromSuperview()
        menu = nil
        send(event)
    }

    private func renderVotes(animated: Bool) {
        guard let data else { return }
        let selectedVoteID = data.selectedVoteId
        let total = data.voteOptions.reduce(0) { $0 + $1.voteCount }
        let winner = data.voteOptions.max { $0.voteCount < $1.voteCount }?.id
        let showResults = data.isPeriodDone || data.isVotingLocked || selectedVoteID != nil
        let enabled = data.canVote
        let oldButtons = voteStackView.arrangedSubviews.compactMap { $0 as? VoteOptionControl }
        if oldButtons.count != data.voteOptions.count {
            VoteUI.clear(voteStackView)
            data.voteOptions.forEach { _ in voteStackView.addArrangedSubview(VoteOptionControl()) }
            voteStackView.addArrangedSubview(commentFooter)
            if let last = voteStackView.arrangedSubviews.dropLast().last { voteStackView.setCustomSpacing(10, after: last) }
        }
        let buttons = voteStackView.arrangedSubviews.compactMap { $0 as? VoteOptionControl }
        for (button, option) in zip(buttons, data.voteOptions) {
            let percent = total > 0 ? Int(round(Double(option.voteCount) / Double(total) * 100)) : 0
            let black: Bool
            if total == 0 && data.isPeriodDone { black = false }
            else if data.isPeriodDone || data.isVotingLocked { black = option.id == winner }
            else { black = option.id == selectedVoteID }
            let plain = !showResults || (total == 0 && data.isVotingLocked && !data.isPeriodDone)
            button.setConfiguration(.init(option: option, percent: percent, showResults: showResults, black: black,
                                          plain: plain, selected: option.id == selectedVoteID, isEnabled: enabled,
                                          animated: animated, delegate: self))
        }
        commentFooter.setConfiguration(.init(voteCount: total, commentCount: data.commentCount, isClosed: data.isPeriodDone, delegate: self))
    }

}

extension VoteFeedView: BNFeedCommentFooterViewDelegate, BNFeedCommentPreviewViewDelegate, VoteOptionControlDelegate {
    func voteOptionControl(_ control: VoteOptionControl, didTap optionID: Int) { send(.vote(optionID)) }
    func feedCommentFooterViewDidTapComments(_ view: BNFeedCommentFooterView) { send(.comments) }
    func feedCommentPreviewViewDidTap(_ view: BNFeedCommentPreviewView) { send(.comments) }


}

/// Draws in its own bounds after Auto Layout resolves the profile and preview anchors.
private final class VoteFeedThreadLineView: UIView {
    override class var layerClass: AnyClass { CAShapeLayer.self }

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isHidden = true
        guard let shape = layer as? CAShapeLayer else { return }
        shape.fillColor = UIColor.clear.cgColor
        shape.strokeColor = ColorPalette.gray300.cgColor
        shape.lineWidth = 1.2
        shape.lineCap = .round
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let shape = layer as? CAShapeLayer else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard bounds.width > 0, bounds.height > 0 else {
            shape.path = nil
            return
        }
        let radius = min(10, min(bounds.width, bounds.height))
        let path = UIBezierPath()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: 0, y: bounds.height - radius))
        path.addQuadCurve(
            to: CGPoint(x: radius, y: bounds.height),
            controlPoint: CGPoint(x: 0, y: bounds.height)
        )
        path.addLine(to: CGPoint(x: bounds.width, y: bounds.height))
        shape.path = path.cgPath
    }
}

private final class VoteProductImageView: UIView {
    private let gradient = CAGradientLayer()
    private let imageURL: URL?
    private let imageView = UIImageView()
    private let fallback = BNImageView(.product, tintColor: ColorPalette.gray400, size: BNImageSize(48))
    private var requestedPixelSize: CGSize?

    init(url: String) {
        imageURL = URL(string: url)
        super.init(frame: .zero)
        backgroundColor = ColorPalette.gray200
        layer.cornerRadius = 14
        layer.borderWidth = 1
        layer.borderColor = ColorPalette.gray300.cgColor
        clipsToBounds = true
        imageView.contentMode = .scaleAspectFill
        addSubview(imageView)
        imageView.snp.makeConstraints { $0.edges.equalToSuperview() }
        fallback.isHidden = true
        addSubview(fallback)
        fallback.snp.makeConstraints { $0.center.equalToSuperview() }
        gradient.colors = [UIColor.clear.cgColor, UIColor(white: 0.1, alpha: 0.4).cgColor]
        gradient.startPoint = CGPoint(x: 0.5, y: 0.61)
        gradient.endPoint = CGPoint(x: 0.5, y: 1.12)
        layer.addSublayer(gradient)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        loadImageIfNeeded()
    }

    private func loadImageIfNeeded() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        guard let imageURL else {
            fallback.isHidden = false
            return
        }
        let scale = max(traitCollection.displayScale, 1)
        let pixelSize = CGSize(width: ceil(bounds.width * scale), height: ceil(bounds.height * scale))
        guard requestedPixelSize != pixelSize else { return }
        // Wait for Auto Layout so the processor never decodes a full-size image for a thumbnail.
        requestedPixelSize = pixelSize
        imageView.kf.cancelDownloadTask()
        fallback.isHidden = true
        let displaySize = CGSize(width: pixelSize.width / scale, height: pixelSize.height / scale)
        imageView.kf.setImage(
            with: imageURL,
            options: [
                .processor(DownsamplingImageProcessor(size: displaySize)),
                .scaleFactor(scale)
            ]
        ) { [weak self] result in
            guard let self, requestedPixelSize == pixelSize else { return }
            if case .failure = result {
                fallback.isHidden = false
            }
        }
    }
}
