//
//  VoteLayoutTests.swift
//  VoteTests
//
//  Created by 문종식 on 2026/10/06.
//

@testable import Auth
import Core
import DesignSystem
import Domain
import UIKit
import XCTest
@testable import Vote

@MainActor
final class VoteLayoutTests: XCTestCase {
    private enum LayoutBaseline {
        // 화면 배율에 따른 글꼴 높이 반올림을 허용합니다.
        static let smallButtonHeightRange: ClosedRange<CGFloat> = 40...41
        static let menuLineHeight: CGFloat = 24.25
    }

    private let sizes = [CGSize(width: 320, height: 568), CGSize(width: 393, height: 852)]

    func testSmallButtonSizeAndAction() {
        DesignSystem.BNFont.loadFonts()
        var tapped = false
        let native = DesignSystem.BNButton(text: "투표 등록하기", type: .secondarySmall, state: .enabled) { tapped = true }
        XCTAssertTrue(LayoutBaseline.smallButtonHeightRange.contains(native.intrinsicContentSize.height))
        XCTAssertGreaterThan(native.intrinsicContentSize.width, native.titleLabel?.intrinsicContentSize.width ?? 0)
        native.sendActions(for: .touchUpInside)
        XCTAssertTrue(tapped)
    }

    func testHomeBannerLayoutAndActions() {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let delegate = HomeBannerDelegateSpy()
            let banner = HomeBannerView()
            banner.delegate = delegate
            banner.translatesAutoresizingMaskIntoConstraints = false
            let container = UIView(frame: CGRect(x: 0, y: 0, width: size.width - 40, height: 202))
            container.addSubview(banner)
            NSLayoutConstraint.activate([
                banner.leadingAnchor.constraint(equalTo: container.leadingAnchor),
                banner.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                banner.topAnchor.constraint(equalTo: container.topAnchor),
                banner.bottomAnchor.constraint(equalTo: container.bottomAnchor)
            ])
            container.layoutIfNeeded()
            let image = banner.subviews.compactMap { $0 as? UIImageView }.first
            XCTAssertNotNil(image?.image)
            let buttons = banner.subviews.compactMap { $0 as? UIButton }
            let action = buttons.first { $0.configuration?.attributedTitle != nil }
            let close = buttons.first { $0 !== action }
            XCTAssertEqual(close?.bounds.size, CGSize(width: 24, height: 24))
            XCTAssertEqual(close?.imageView?.bounds.size, CGSize(width: 16, height: 16))
            action?.layoutIfNeeded()
            XCTAssertEqual(action?.configuration?.background.image?.size, action?.bounds.size)
            XCTAssertEqual(action?.frame.height ?? 0, 44, accuracy: 0.01)
            XCTAssertEqual(action?.frame.minX ?? 0, 18, accuracy: 0.01)
            XCTAssertEqual(action?.frame.maxY ?? 0, container.bounds.height - 16, accuracy: 0.01)
            let label = action?.titleLabel
            XCTAssertEqual(label?.text, "고민되는 소비가 있나요?")
            XCTAssertTrue(action?.bounds.contains(label?.frame ?? .zero) == true, "CTA bounds: \(String(describing: action?.bounds)), label: \(String(describing: label?.frame))")
            action?.sendActions(for: .touchUpInside)
            close?.sendActions(for: .touchUpInside)
            XCTAssertEqual(delegate.createCount, 1)
            XCTAssertEqual(delegate.closeCount, 1)

            let previousGradientSize = action?.configuration?.background.image?.size
            container.frame.size.width += 40
            container.setNeedsLayout()
            container.layoutIfNeeded()
            XCTAssertNotEqual(action?.configuration?.background.image?.size, previousGradientSize)
            XCTAssertEqual(action?.configuration?.background.image?.size, action?.bounds.size)
        }
    }

    func testHomeTabsKeepHotCategoriesAndHideChiikawaFiltersWhenChromeReturns() async throws {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            repository.votes = [VoteTestRepository.sampleVote()]
            let reactor = HomeReactor(
                feedRepository: repository, notificationStore: VoteTestNotificationStore(), userRepository: repository,
                reportFeedRepository: repository, analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
            let controller = HomeViewController(reactor: reactor)
            let window = UIWindow(frame: CGRect(origin: .zero, size: size))
            window.rootViewController = controller
            window.makeKeyAndVisible()
            defer { window.isHidden = true }
            try? await Task.sleep(for: .milliseconds(80))
            controller.view.layoutIfNeeded()
            let views = descendants(of: controller.view)
            let chips = views.compactMap { $0 as? BNChip }
            let filter = try XCTUnwrap(views.first { $0.accessibilityLabel == "투표 상태 필터" })
            let expectedTabs: [HomeTab] = [.voteFeed, .hot, .category(.chiikawa), .myVotes]
            XCTAssertEqual(reactor.currentState.visibleTabs, expectedTabs)
            let tabTitles = views.compactMap { $0 as? UILabel }.filter {
                $0.superview is UIControl && !($0.superview is BNChip) && expectedTabs.map(\.title).contains($0.text ?? "")
            }
            XCTAssertEqual(tabTitles.map(\.text), expectedTabs.map { Optional($0.title) })
            XCTAssertFalse(chips.isEmpty)
            XCTAssertTrue(isVisible(filter))

            reactor.send(.selectTab(.hot))
            try? await Task.sleep(for: .milliseconds(80))
            controller.view.layoutIfNeeded()
            XCTAssertFalse(isVisible(filter))
            XCTAssertTrue(chips.allSatisfy(isVisible))
            let firstChip = try XCTUnwrap(chips.first)
            XCTAssertEqual(firstChip.convert(firstChip.bounds, to: controller.view).minX, 20, accuracy: 0.5)

            reactor.send(.selectTab(.category(.chiikawa)))
            reactor.send(.setChromeVisible(false))
            reactor.send(.setChromeVisible(true))
            try? await Task.sleep(for: .milliseconds(80))
            controller.view.layoutIfNeeded()
            XCTAssertFalse(isVisible(filter))
            XCTAssertTrue(chips.allSatisfy { !isVisible($0) })
            for title in tabTitles {
                XCTAssertGreaterThanOrEqual(title.bounds.width, title.intrinsicContentSize.width - 0.5)
            }

            reactor.send(.selectTab(.myVotes))
            try? await Task.sleep(for: .milliseconds(80))
            XCTAssertTrue(isVisible(filter))
            XCTAssertTrue(chips.allSatisfy(isVisible))
        }
    }

    private func isVisible(_ view: UIView) -> Bool {
        !sequence(first: view, next: { $0.superview }).contains { $0.isHidden }
    }

    private func render(_ controller: UIViewController, size: CGSize, name: String) async {
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        controller.additionalSafeAreaInsets = UIEdgeInsets(top: size.width == 320 ? 20 : 59, left: 0, bottom: size.width == 320 ? 0 : 34, right: 0)
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.loadViewIfNeeded()
        controller.view.frame = window.bounds
        try? await Task.sleep(for: .milliseconds(120))
        controller.view.layoutIfNeeded()
        if name == "composer-native" {
            let views = descendants(of: controller.view)
            let category = views.compactMap { $0 as? UILabel }.first { $0.text == "카테고리 추가" }
            XCTAssertNotNil(category)
            if let category {
                XCTAssertLessThan(category.convert(category.bounds, to: controller.view).minX, 130)
            }
            let post = views.compactMap { $0 as? UIButton }.first { $0.title(for: .normal) == "투표 게시!" }
            XCTAssertEqual(post?.bounds.height ?? 0, 40.25, accuracy: 1 / window.screen.scale)
        }
        if name == "my-page-native" {
            let views = descendants(of: controller.view)
            let labels = views.compactMap { $0 as? UILabel }
            let menuTitles = ["계정 정보", "차단된 계정", "약관 및 정책", "의견 남기기"]
            let menuLabels = menuTitles.compactMap { title in labels.first { $0.text == title } }
            XCTAssertEqual(menuLabels.count, menuTitles.count)
            for (index, label) in menuLabels.enumerated() {
                XCTAssertEqual(label.font, DesignSystem.BNFont.uiFont(.p1m))
                XCTAssertEqual(label.bounds.height, LayoutBaseline.menuLineHeight, accuracy: 1 / window.screen.scale)
                XCTAssertEqual(label.convert(label.bounds, to: controller.view).minX, 20, accuracy: 0.01)
                if index > 0 {
                    let previous = menuLabels[index - 1]
                    let gap = label.convert(label.bounds, to: controller.view).minY - previous.convert(previous.bounds, to: controller.view).maxY
                    XCTAssertEqual(gap, 9 + 25 + 9, accuracy: 0.01)
                }
            }
            let divider = views.compactMap { $0 as? DesignSystem.BNDivider }.first
            XCTAssertEqual(divider?.bounds.width ?? 0, size.width, accuracy: 0.01)
            XCTAssertEqual(divider?.bounds.height ?? 0, 2, accuracy: 0.01)
            if let profile = views.compactMap({ $0 as? AuthProfileImageView }).first, let divider {
                let gap = divider.convert(divider.bounds, to: controller.view).minY - profile.convert(profile.bounds, to: controller.view).maxY
                XCTAssertEqual(profile.bounds.size, CGSize(width: 42, height: 42))
                XCTAssertEqual(gap, 20, accuracy: 0.01)
            }
            let versionTitle = labels.first { $0.text == "앱버전" }
            XCTAssertEqual(versionTitle?.font, DesignSystem.BNFont.uiFont(.p4m))
            if let versionTitle, let lastMenu = menuLabels.last {
                let gap = versionTitle.convert(versionTitle.bounds, to: controller.view).minY - lastMenu.convert(lastMenu.bounds, to: controller.view).maxY
                XCTAssertEqual(gap, 9 + 20, accuracy: 0.01)
            }
            let scrollView = controller.view.subviews.compactMap { $0 as? UIScrollView }.first
            XCTAssertEqual(scrollView?.frame.maxY ?? 0, controller.view.safeAreaLayoutGuide.layoutFrame.maxY, accuracy: 0.01)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
            controller.view.layer.render(in: context.cgContext)
        }
        XCTAssertEqual(image.size, size)
        XCTAssertGreaterThan(image.pngData()?.count ?? 0, 1000)
        let attachment = XCTAttachment(image: image)
        attachment.name = "\(name)-\(Int(size.width))"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertFalse(controller.view.hasAmbiguousLayout, name)
        window.isHidden = true
        window.rootViewController = nil
    }

    private func descendants(of view: UIView) -> [UIView] {
        view.subviews.flatMap { [$0] + descendants(of: $0) }
    }

    func testMyPageSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            let navigator = MyPageLayoutNavigator()
            let reactor = MyPageReactor(userRepository: repository, argument: .init(navigator: navigator))
            await render(MyPageViewController(reactor: reactor), size: size, name: "my-page-native")
        }
    }

    func testHomeSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            repository.votes = [VoteTestRepository.sampleVote()]
            let store = VoteTestNotificationStore()
            let reactor = HomeReactor(feedRepository: repository, notificationStore: store, userRepository: repository, reportFeedRepository: repository, analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
            await render(HomeViewController(reactor: reactor), size: size, name: "home-native")
        }
    }

    func testNotificationSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            let store = VoteTestNotificationStore()
            let reactor = NotificationReactor(notificationStore: store, argument: .init(navigator: repository))
            await render(NotificationViewController(reactor: reactor), size: size, name: "notification-native")
        }
    }

    func testEmptyAndErrorHomeSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            for shouldFail in [false, true] {
                let repository = VoteTestRepository()
                repository.shouldFail = shouldFail
                let store = VoteTestNotificationStore()
                let reactor = HomeReactor(feedRepository: repository, notificationStore: store, userRepository: repository, reportFeedRepository: repository, analytics: repository, homeTabConfigRepository: repository, argument: .init(navigator: repository))
                let state = shouldFail ? "error" : "empty"
                await render(HomeViewController(reactor: reactor), size: size, name: "home-\(state)-native")
            }
        }
    }

    func testFeedDetailSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            await render(FeedDetailViewController(reactor: FeedDetailReactor(feedRepository: repository, userRepository: repository, commentRepository: repository, argument: .init(feedID: 42))), size: size, name: "detail-native")
        }
    }

    func testComposerSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let repository = VoteTestRepository()
            let reactor = CreateVoteReactor(uploadsRepository: repository, feedRepository: repository, pendingVoteCreateInfoRepository: repository, userRepository: repository, analytics: repository, argument: .init())
            await render(CreateVoteViewController(reactor: reactor), size: size, name: "composer-native")
        }
    }

    func testImageEditorSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        let data = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 80)).pngData { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 60, height: 80))
            UIColor.green.setFill(); context.fill(CGRect(x: 60, y: 0, width: 60, height: 80))
        }
        for size in sizes {
            await render(ImageEditorViewController(reactor: ImageEditorReactor(sourceData: data), onDone: { _ in }), size: size, name: "editor-native")
        }
    }

    func testImageViewerSnapshots() async {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            await render(FullScreenImageViewController(reactor: FullScreenImageReactor(imageURLs: ["invalid-image"])), size: size, name: "viewer-native")
        }
    }
}

private final class MyPageLayoutNavigator: AuthNavigator {
    func navigateToProfileEdit() {}
    func navigateToTerms() {}
    func navigateToAccountSetting() {}
    func navigateToDeleteAccount() {}
    func navigateToBlockedAccounts() {}
    func navigateToLogin() {}
}

private final class HomeBannerDelegateSpy: HomeBannerViewDelegate {
    var closeCount = 0
    var createCount = 0

    func didTapBannerClose() { closeCount += 1 }
    func didTapBanner() { createCount += 1 }
}

extension VoteLayoutTests {
    func testComposerCategorySheetScrollsToSelection() async throws {
        DesignSystem.BNFont.loadFonts()
        for size in sizes {
            let sheet = VoteComposerSheet.category(selectedCategory: .etc, onCategory: { _ in })
            let window = UIWindow(frame: CGRect(origin: .zero, size: size))
            window.rootViewController = sheet
            window.makeKeyAndVisible()
            defer { window.isHidden = true }
            sheet.loadViewIfNeeded()
            sheet.view.frame = window.bounds
            try await Task.sleep(for: .milliseconds(120))
            sheet.view.layoutIfNeeded()
            let views = descendants(of: sheet.view)
            let scrollView = try XCTUnwrap(views.compactMap { $0 as? UIScrollView }.first)
            let selectedLabel = try XCTUnwrap(views.compactMap { $0 as? UILabel }.first { $0.text == FeedCategory.etc.displayName })
            XCTAssertGreaterThan(scrollView.contentOffset.y, 0)
            XCTAssertTrue(scrollView.bounds.contains(selectedLabel.convert(selectedLabel.bounds, to: scrollView)))
            let container = try XCTUnwrap(sheet.view.subviews.compactMap { $0 as? UIStackView }.first)
            XCTAssertEqual(container.bounds.height, size.height / 2 - 20, accuracy: 0.01)
        }
    }

    func testComposerPhotoSourceDismissesBeforeSelectionOnlyOnce() async throws {
        DesignSystem.BNFont.loadFonts()
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        var events: [String] = []
        let selected = expectation(description: "Photo source selected after dismissal")
        let delegate = BottomSheetDelegateSpy { sheet, action in
            XCTAssertEqual(action, .programmatic)
            XCTAssertNil(sheet.view.window)
            XCTAssertTrue(window.isKeyWindow)
            events.append("dismiss")
        }
        let sheet = VoteComposerSheet.photoSource(
            delegate: delegate,
            onSource: { source in
                XCTAssertEqual(source, .album)
                XCTAssertNil(presenter.presentedViewController)
                events.append("select")
                selected.fulfill()
            }
        )
        XCTAssertTrue(sheet.show(on: presenter))
        defer { sheet.dismissSheet() }
        let sheetWindow = try XCTUnwrap(sheet.view.window)
        XCTAssertTrue(sheetWindow.isKeyWindow)
        XCTAssertGreaterThan(sheetWindow.windowLevel, window.windowLevel)
        let buttons = descendants(of: sheet.view).compactMap { $0 as? FloatingContextMenuButton }
        let album = try XCTUnwrap(buttons.first {
            descendants(of: $0).compactMap { $0 as? UILabel }.contains { $0.text == "앨범에서 사진 선택" }
        })
        album.sendActions(for: .touchUpInside)
        album.sendActions(for: .touchUpInside)
        await fulfillment(of: [selected], timeout: 2)
        XCTAssertEqual(events, ["dismiss", "select"])
    }

    func testComposerSheetBackgroundDismissesWithoutSelection() async throws {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 393, height: 852))
        let presenter = UIViewController()
        window.rootViewController = presenter
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let dismissed = expectation(description: "Dismiss callback")
        let delegate = BottomSheetDelegateSpy { sheet, action in
            XCTAssertEqual(action, .backgroundTap)
            XCTAssertNil(sheet.view.window)
            XCTAssertTrue(window.isKeyWindow)
            dismissed.fulfill()
        }
        let sheet = VoteComposerSheet.category(
            selectedCategory: nil, delegate: delegate,
            onCategory: { _ in XCTFail("Background tap must not select a category") }
        )
        XCTAssertTrue(sheet.show(on: presenter))
        defer { sheet.dismissSheet() }
        let sheetWindow = try XCTUnwrap(sheet.view.window)
        XCTAssertTrue(sheetWindow.isKeyWindow)
        XCTAssertGreaterThan(sheetWindow.windowLevel, window.windowLevel)
        let background = try XCTUnwrap(sheet.view.subviews.compactMap { $0 as? UIControl }.first)
        background.sendActions(for: .touchUpInside)
        await fulfillment(of: [dismissed], timeout: 2)
        XCTAssertNil(presenter.presentedViewController)
    }
}

@MainActor
private final class BottomSheetDelegateSpy: BNBottomSheetDelegate {
    private let onDismiss: (BNBottomSheetViewController, BNBottomSheetViewController.Action) -> Void

    init(onDismiss: @escaping (BNBottomSheetViewController, BNBottomSheetViewController.Action) -> Void) {
        self.onDismiss = onDismiss
    }

    func bottomSheet(_ bottomSheet: BNBottomSheetViewController, didDismissWith action: BNBottomSheetViewController.Action) {
        onDismiss(bottomSheet, action)
    }
}
