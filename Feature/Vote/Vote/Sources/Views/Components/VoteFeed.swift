//
//  VoteFeed.swift
//  Vote
//
//  Created by 이조은 on 1/31/26.
//

import SwiftUI
import SafariServices
import UIKit
import DesignSystem
import Kingfisher

// MARK: - Main: VoteFeed
public struct VoteFeed: View {
    let data: VoteFeedData
    let showLinkTooltip: Bool
    let showBottomDivider: Bool
    let onDelete: () -> Void
    let onReport: () -> Void
    let onBlock: () -> Void
    let onCopyShareLink: () -> Void
    let onVote: (Int) -> Void
    let onOpenImageViewer: ([String], Int) -> Void

    @State private var selectedVoteId: Int?
    @State private var showMenu: Bool = false
    @State private var showBlockAlert: Bool = false
    @State private var shareURL: URL?
    @State private var shareSheetDetent: PresentationDetent = .medium

    public init(
        data: VoteFeedData,
        showLinkTooltip: Bool = false,
        showBottomDivider: Bool = true,
        onDelete: @escaping () -> Void = {},
        onReport: @escaping () -> Void = {},
        onBlock: @escaping () -> Void = {},
        onCopyShareLink: @escaping () -> Void = {},
        onVote: @escaping (Int) -> Void = { _ in },
        onOpenImageViewer: @escaping ([String], Int) -> Void = { _, _ in }
    ) {
        self.data = data
        self.showLinkTooltip = showLinkTooltip
        self.showBottomDivider = showBottomDivider
        self._selectedVoteId = State(initialValue: data.selectedVoteId)
        self.onDelete = onDelete
        self.onReport = onReport
        self.onBlock = onBlock
        self.onCopyShareLink = onCopyShareLink
        self.onVote = onVote
        self.onOpenImageViewer = onOpenImageViewer
    }

    public var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                FeedHeader(
                    userProfileImageURL: data.userProfileImageURL,
                    userName: data.userName,
                    category: data.category,
                    timeAgo: data.timeAgo,
                    canShowMenu: data.canShowMenu,
                    showMenu: $showMenu
                )
                .padding(.top, 20)
                .padding(.horizontal, 20)

                FeedContent(
                    title: data.title,
                    content: data.content,
                    productImageURLs: data.productImageURLs,
                    firstImageSize: data.firstImageSize,
                    price: data.price,
                    link: data.link,
                    showLinkTooltip: showLinkTooltip,
                    voteOptions: data.voteOptions,
                    isPeriodDone: data.isPeriodDone,
                    isVotingLocked: data.isVotingLocked,
                    selectedVoteId: selectedVoteId,
                    onVote: { optionId in
                        withAnimation { selectedVoteId = optionId }
                        onVote(optionId)
                    },
                    onImageTap: { index in
                        onOpenImageViewer(Array(data.productImageURLs.prefix(3)), index)
                    }
                )
            }
            .overlay(alignment: .topTrailing) {
                if showMenu {
                    FloatingContextMenu(
                        menuButtons: contextMenuButtons
                    )
                    .padding(.top, 50)
                    .padding(.trailing, 20)
                }
            }
            if showBottomDivider {
                BNDivider(size: .s)
                    .padding(.horizontal, 20)
            }
        }
        .bnAlert(
            isPresented: $showBlockAlert,
            isEnableDismiss: true,
            config: BNAlertConfig(
                title: "\(data.userName)님을 차단하시겠어요?",
                message: "차단한 사용자의 게시글은 더 이상 보이지 않아요.",
                buttons: [
                    .cancel,
                    BNAlertButtonConfig(text: "차단하기", type: .primary) {
                        onBlock()
                    }
                ]
            )
        )
        .sheet(isPresented: Binding(
            get: { shareURL != nil },
            set: {
                if !$0 {
                    shareURL = nil
                    shareSheetDetent = .medium
                }
            }
        )) {
            if let shareURL {
                ActivityView(activityItems: [shareURL]) { activityType, completed in
                    guard completed, activityType == .copyToPasteboard else { return }
                    onCopyShareLink()
                }
                    .presentationDetents(
                        [.medium, .large],
                        selection: $shareSheetDetent
                    )
            }
        }
        .onChange(of: data.selectedVoteId) { _, newValue in
            guard selectedVoteId == nil, let newValue else { return }
            selectedVoteId = newValue
        }
    }

    private var contextMenuButtons: [FloatingContextMenuButton] {
        [
            FloatingContextMenuButton(text: "공유하기") {
                showMenu = false
                shareURL = FeedShareURLBuilder.url(feedId: data.id)
            }
        ] + feedActionMenuButtons
    }

    private var feedActionMenuButtons: [FloatingContextMenuButton] {
        if data.isMine {
            return [
                FloatingContextMenuButton(text: "삭제하기") {
                    showMenu = false
                    onDelete()
                }
            ]
        }

        return [
            FloatingContextMenuButton(text: "신고하기") {
                showMenu = false
                onReport()
            },
            FloatingContextMenuButton(text: "차단하기") {
                showMenu = false
                showBlockAlert = true
            }
        ]
    }
}

private enum FeedShareURLBuilder {
    private static let scheme = "https"
    private static let host = "buy-or-not.com"
    private static let feedPathPrefix = "/feed"

    static func url(feedId: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "\(feedPathPrefix)/\(feedId)"
        return components.url
    }
}

private struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    let onComplete: (UIActivity.ActivityType?, Bool) -> Void

    init(
        activityItems: [Any],
        onComplete: @escaping (UIActivity.ActivityType?, Bool) -> Void = { _, _ in }
    ) {
        self.activityItems = activityItems
        self.onComplete = onComplete
    }

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let viewController = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: nil
        )
        viewController.completionWithItemsHandler = { activityType, completed, _, _ in
            onComplete(activityType, completed)
        }
        return viewController
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - FeedHeader

private struct FeedHeader: View {
    let userProfileImageURL: String
    let userName: String
    let category: String
    let timeAgo: String
    let canShowMenu: Bool
    @Binding var showMenu: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            KFImage.url(URL(string: userProfileImageURL))
                .placeholder { ProgressView() }
                .resizable()
                .scaledToFill()
                .frame(width: 32, height: 32)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    BNText(userName)
                        .style(style: .b6m, color: ColorPalette.gray800)

                    BNImage(.right)
                        .resizable()
                        .frame(width: 10, height: 10)
                        .foregroundStyle(ColorPalette.gray600)

                    BNText(category)
                        .style(style: .b6m, color: ColorPalette.gray800)

                    Spacer()
                }

                BNText(timeAgo)
                    .style(style: .b7m, color: ColorPalette.gray600)
            }

            if canShowMenu {
                Button {
                    showMenu.toggle()
                } label: {
                    BNImage(.combined_shape)
                        .resizable()
                        .renderingMode(.template)
                        .frame(width: 20, height: 20)
                        .foregroundStyle(ColorPalette.gray500)
                }
            }
        }
    }
}

// MARK: - FeedContent

private struct FeedContent: View {
    let title: String?
    let content: String
    let productImageURLs: [String]
    let firstImageSize: CGSize?
    let price: String
    let link: String?
    let showLinkTooltip: Bool
    let voteOptions: [VoteGroup.VoteOption]
    let isPeriodDone: Bool
    let isVotingLocked: Bool
    let selectedVoteId: Int?
    let onVote: (Int) -> Void
    let onImageTap: (Int) -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                if let title {
                    BNText(title)
                        .style(style: .s3sb, color: ColorPalette.gray950)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                BNText(content)
                    .style(style: .p3m, color: ColorPalette.gray800)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.leading, 4)

            if !productImageURLs.isEmpty {
                ProductImageCarousel(
                    imageURLs: productImageURLs,
                    firstImageSize: firstImageSize,
                    price: price,
                    link: link,
                    showLinkTooltip: showLinkTooltip,
                    onImageTap: onImageTap
                )
                .padding(.top, 12)
            }

            VoteGroup(
                options: voteOptions,
                isPeriodDone: isPeriodDone,
                isVotingLocked: isVotingLocked,
                selectedOptionId: selectedVoteId,
                onVote: onVote
            )
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 20)
        }
    }
}

private struct ProductImageCarousel: View {
    let imageURLs: [String]
    let firstImageSize: CGSize?
    let price: String
    let link: String?
    let showLinkTooltip: Bool
    let onImageTap: (Int) -> Void

    private let tooltipBg = Color(red: 0.23, green: 0.24, blue: 0.24).opacity(0.8)

    private var prefixedImages: [String] { Array(imageURLs.prefix(3)) }
    private var hasMultipleImages: Bool { prefixedImages.count > 1 }

    private static func computeImageHeight(size: CGSize?, imageWidth: CGFloat) -> CGFloat {
        guard let size, size.width != 0, size.height != 0 else { return imageWidth }
        if size.width == size.height   { return imageWidth }            // 1:1
        else if size.width > size.height { return imageWidth * 4 / 5 } // 5:4 (가로 > 세로)
        else                           { return imageWidth * 5 / 4 }   // 4:5 (가로 < 세로)
    }

    @State private var carouselHeight: CGFloat
    @State private var safariURL: URL?
    @State private var tooltipDismissed = false

    init(
        imageURLs: [String],
        firstImageSize: CGSize?,
        price: String,
        link: String?,
        showLinkTooltip: Bool,
        onImageTap: @escaping (Int) -> Void
    ) {
        self.imageURLs = imageURLs
        self.firstImageSize = firstImageSize
        self.price = price
        self.link = link
        self.showLinkTooltip = showLinkTooltip
        self.onImageTap = onImageTap
        let imageWidth = UIScreen.main.bounds.width - 40
        _carouselHeight = State(initialValue: Self.computeImageHeight(size: firstImageSize, imageWidth: imageWidth))
    }

    var body: some View {
        GeometryReader { geometry in
            let fullWidth = geometry.size.width
            let imageWidth = fullWidth - 40
            let imageHeight = Self.computeImageHeight(size: firstImageSize, imageWidth: imageWidth)

            ZStack(alignment: .topLeading) {
                if hasMultipleImages {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(prefixedImages.enumerated()), id: \.offset) { index, url in
                                imageCell(url: url, index: index, width: imageWidth, height: imageHeight)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .contentMargins(.horizontal, 20, for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned)
                    .frame(width: fullWidth, height: imageHeight)
                } else if let url = prefixedImages.first {
                    ScrollView(.horizontal, showsIndicators: false) {
                        imageCell(url: url, index: 0, width: imageWidth, height: imageHeight)
                    }
                    .contentMargins(.horizontal, 20, for: .scrollContent)
                    .scrollDisabled(true)
                    .frame(width: fullWidth, height: imageHeight)
                }
            }
            .frame(width: fullWidth, height: imageHeight)
            .onAppear { carouselHeight = imageHeight }
        }
        .frame(maxWidth: .infinity)
        .frame(height: carouselHeight)
        .sheet(isPresented: Binding(
            get: { safariURL != nil },
            set: { if !$0 { safariURL = nil } }
        )) {
            if let url = safariURL {
                SafariView(url: url)
                    .ignoresSafeArea()
            }
        }
    }

    @ViewBuilder
    private func imageCell(url: String, index: Int, width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            KFImage.url(URL(string: url))
                .placeholder { Color(ColorPalette.gray200) }
                .onFailureView {
                    Color(ColorPalette.gray200)
                        .overlay {
                            BNImage(.product)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 48)
                                .foregroundStyle(ColorPalette.gray400)
                        }
                }
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14))

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: Color(red: 0.1, green: 0.1, blue: 0.1).opacity(0.4), location: 1.0)
                ],
                startPoint: UnitPoint(x: 0.5, y: 0.61),
                endPoint: UnitPoint(x: 0.5, y: 1.12)
            )
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .allowsHitTesting(false)

            if index == 0 {
                BNText(price)
                    .style(style: .h4b, color: ColorPalette.gray0)
                    .shadow(color: Color.black.opacity(0.3), radius: 4, x: 0, y: 4)
                    .padding(.leading, 16)
                    .padding(.bottom, 16)
            }
        }
        .frame(width: width, height: height)
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(ColorPalette.gray300, lineWidth: 1)
        }
        .overlay(alignment: .topTrailing) {
            if index == 0 {
                VStack(alignment: .trailing, spacing: 4) {
                    indicatorPill
                    if showLinkTooltip, link != nil, !tooltipDismissed {
                        linkTooltipView
                            .onTapGesture { tooltipDismissed = true }
                    }
                }
                .padding(.top, 10)
                .padding(.trailing, 10)
            }
        }
        .onTapGesture {
            onImageTap(index)
        }
    }

    @ViewBuilder
    private var indicatorPill: some View {
        if let urlStr = link, !urlStr.isEmpty {
            Button {
                if let url = URL(string: urlStr) { safariURL = url }
            } label: {
                BNImage(.link)
                    .style(color: ColorPalette.gray0, size: 20)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.4))
            .clipShape(Capsule())
        }
    }

    private var linkTooltipView: some View {
        VStack(alignment: .trailing, spacing: 0) {
            LinkTooltipArrow()
                .fill(tooltipBg)
                .frame(width: 10, height: 5)
                .padding(.trailing, 15)

            BNText("상품 링크를 확인해보세요!")
                .style(style: .b5m, color: ColorPalette.gray0)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.ultraThinMaterial)
                        .overlay {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(tooltipBg)
                        }
                }
        }
    }
}

private struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

private struct LinkTooltipArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Preview
#Preview {
    let _ = BNFont.loadFonts()

    let sampleData = VoteFeedData(
        id: "1",
        userName: "참새방앗간12456",
        userProfileImageURL: "https://www.studiopeople.kr/common/img/default_profile.png",
        category: "패션 ∙ 잡화",
        timeAgo: "6시간 전",
        title: "장화 살지말지 고민됩니다",
        content: "이거 저 사봤는데 겁나 무겁고.. 그냥 그래요.. 근데 디자인은 진짜 이쁜데 일상에서 신기는 좀 애매한 것 같아요.",
        productImageURLs: [
            "https://www.locknlock.com/kor/image/story/lounge/ex/vr/tvahbryl/html/56994767otqf.jpg",
            "https://www.locknlock.com/kor/image/story/lounge/ex/vr/tvahbryl/html/56994767otqf.jpg"
        ],
        price: "₩ 31,900",
        link: "https://example.com/product",
        voteOptions: [
            .init(id: 0, text: "사! 가즈아!", voteCount: 10, imageURL: ""),
            .init(id: 1, text: "애매하긴 해..", voteCount: 90, imageURL: "")
        ]
    )

    NavigationStack {
        VoteFeed(
            data: sampleData,
            showLinkTooltip: true,
            onDelete: { print("Delete tapped") },
            onReport: { print("Report tapped") },
            onVote: { optionId in print("Voted for option: \(optionId)") }
        )
        .padding(.horizontal, 20)
    }
}
