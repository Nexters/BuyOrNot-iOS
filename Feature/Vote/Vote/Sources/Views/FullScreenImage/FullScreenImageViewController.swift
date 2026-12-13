//
//  FullScreenImageViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Combine
import CombineReactor
import DesignSystem
import SnapKit
import UIKit

public final class FullScreenImageViewController: VoteScreenViewController, ReactorView {
    public let reactor: FullScreenImageReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let pageController = UIPageViewController(transitionStyle: .scroll, navigationOrientation: .horizontal)
    private lazy var closeButton = VoteUI.iconButton(.close, color: ColorPalette.gray0, size: 24) { [weak self] in self?.reactor.send(.close) }
    private let pageLabel = BNText("", style: .b6m, color: ColorPalette.gray0)
    private lazy var pagePill = VoteUI.inset(pageLabel, UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12))
    private var pages: [UIViewController] = []
    private var lastDismissEventID = 0

    // MARK: - Life Cycle
    public init(reactor: FullScreenImageReactor, onBack: (() -> Void)? = nil) {
        self.reactor = reactor
        super.init(onBack: onBack)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    public override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    public override func viewDidLoad() { super.viewDidLoad(); setupUI(); bind(reactor: reactor) }
    public override func viewWillAppear(_ animated: Bool) { super.viewWillAppear(animated); navigationController?.setNavigationBarHidden(true, animated: false) }

    public func bind(reactor: FullScreenImageReactor) {
        reactor.state.receive(on: DispatchQueue.main).sink { [weak self] state in
            guard let self else { return }
            pageLabel.text = "\(state.currentIndex + 1) / \(state.imageURLs.count)"
            pageLabel.apply(style: .b6m, color: ColorPalette.gray0)
            UIView.animate(withDuration: 0.2) { self.closeButton.alpha = state.showsChrome ? 1 : 0; self.pagePill.alpha = state.showsChrome ? 1 : 0 }
            closeButton.isUserInteractionEnabled = state.showsChrome
            if state.dismissEventID != lastDismissEventID { lastDismissEventID = state.dismissEventID; close() }
        }.store(in: &cancellables)
    }

    private func setupUI() {
        view.backgroundColor = .black
        pages = reactor.currentState.imageURLs.map { url in
            let page = UIViewController()
            page.view = RemoteImageZoomView(url: url, onSingleTap: { [weak self] in self?.reactor.send(.toggleChrome) }, onDismiss: { [weak self] in self?.reactor.send(.close) })
            return page
        }
        pageController.dataSource = self
        pageController.delegate = self
        addChild(pageController)
        view.addSubview(pageController.view)
        pageController.view.snp.makeConstraints { $0.edges.equalToSuperview() }
        pageController.didMove(toParent: self)
        if pages.indices.contains(reactor.currentState.currentIndex) { pageController.setViewControllers([pages[reactor.currentState.currentIndex]], direction: .forward, animated: false) }
        view.addSubview(closeButton)
        view.addSubview(pagePill)
        closeButton.snp.makeConstraints { $0.leading.equalToSuperview().offset(10); $0.top.equalTo(view.safeAreaLayoutGuide).offset(6) }
        pagePill.backgroundColor = UIColor.white.withAlphaComponent(0.16)
        pagePill.layer.cornerRadius = 14
        pagePill.isUserInteractionEnabled = false
        pagePill.snp.makeConstraints { $0.centerX.equalToSuperview(); $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(24) }
    }
}

// MARK: - UIPageViewControllerDataSource
extension FullScreenImageViewController: UIPageViewControllerDataSource {
    public func pageViewController(_ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(of: viewController), index > 0 else { return nil }
        return pages[index - 1]
    }
    public func pageViewController(_ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
        guard let index = pages.firstIndex(of: viewController), index + 1 < pages.count else { return nil }
        return pages[index + 1]
    }
}

// MARK: - UIPageViewControllerDelegate
extension FullScreenImageViewController: UIPageViewControllerDelegate {
    public func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool, previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
        guard completed, let page = pageViewController.viewControllers?.first, let index = pages.firstIndex(of: page) else { return }
        reactor.send(.selectPage(index))
    }
}
