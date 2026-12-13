//
//  HomeViewController.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import Combine
import CombineReactor
import DesignSystem
import Domain
import SnapKit
import UIKit

public final class HomeViewController: UIViewController, ReactorView, VoteFeedPresenting {
    private enum Layout {
        static let statusFilterInset: CGFloat = 56
    }

    public let reactor: HomeReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let rootStack = VoteUI.stack()
    private let navigationBar = UIView()
    private let bannerView = HomeBannerView()
    private let tabsScrollView = UIScrollView()
    private let tabs = VoteUI.stack(axis: .horizontal, spacing: 18)
    private let categoryContainer = UIView()
    private let categoryScrollView = UIScrollView()
    private let categoryStack = VoteUI.stack(axis: .horizontal, spacing: 6)
    private let categoryFadeView = HomeCategoryFadeView()
    private lazy var statusFilterButton = VoteUI.iconButton(.list, color: ColorPalette.gray950) { [weak self] in self?.presentFilter() }
    private var categoryLeadingConstraint: Constraint?
    private let tableView = {
        let view = UITableView(frame: .zero, style: .plain)
        view.separatorStyle = .none
        view.backgroundColor = .clear
        view.estimatedRowHeight = 700
        view.rowHeight = UITableView.automaticDimension
        view.contentInsetAdjustmentBehavior = .never
        view.register(VoteFeedTableCell.self, forCellReuseIdentifier: VoteFeedTableCell.reuseIdentifier)
        return view
    }()
    private let badge = BNText("", style: .c2m, color: ColorPalette.gray0)
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let snackBarManager = BNSnackBarManager()
    private lazy var createButton = VoteUI.iconButton(.plus, color: ColorPalette.gray0, size: 24) { [weak self] in self?.reactor.send(.didTapCreateVote) }
    private var categoryChips: [FeedCategory: BNChip] = [:]
    private var allChip: BNChip?
    private var tabLabels: [HomeTab: BNText] = [:]
    private var tabIndicators: [HomeTab: UIView] = [:]
    private var renderedState = HomeState()
    private var lastSnackBarEventID = 0
    private var headerSignature = ""
    private static let defaultChromeAnimationDuration = 0.25
    private var chromeAnimationDuration = defaultChromeAnimationDuration
    private var previousTranslation: CGFloat = 0
    private var previousSampleTime = Date()
    private var sessionStart: Date?
    private var lastVisibleIndex = 0
    private static let nudgeAnchorRow = 1

    // MARK: - Life Cycle
    public init(reactor: HomeReactor) {
        self.reactor = reactor
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        bind(reactor: reactor)
        reactor.send(.viewDidLoad)
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.startSession(); self?.reactor.send(.viewWillAppear) }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.stopSession() }
            .store(in: &cancellables)
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: false)
        startSession()
        reactor.send(.viewWillAppear)
    }

    public override func viewWillDisappear(_ animated: Bool) { super.viewWillDisappear(animated); stopSession() }
    public override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); resizeHeader() }

    public func bind(reactor: HomeReactor) {
        reactor.state.receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.render($0) }.store(in: &cancellables)
    }

    private func setupUI() {
        view.backgroundColor = ColorPalette.gray0
        tableView.dataSource = self
        tableView.delegate = self
        snackBar.setConfiguration(.init(delegate: self))
        snackBar.bind(to: snackBarManager)
        let logo = BNImageView(.logo)
        let notification = VoteUI.iconButton(.notificationFill, color: ColorPalette.gray500) { [weak self] in self?.reactor.send(.didTapNotification) }
        let profile = VoteUI.iconButton(.my, color: ColorPalette.gray500) { [weak self] in self?.reactor.send(.didTapProfile) }
        navigationBar.addSubview(logo)
        navigationBar.addSubview(notification)
        navigationBar.addSubview(profile)
        notification.addSubview(badge)
        badge.textAlignment = .center
        badge.backgroundColor = ColorPalette.red100
        badge.layer.cornerRadius = 8
        badge.clipsToBounds = true
        badge.snp.makeConstraints { $0.top.equalToSuperview().offset(4); $0.leading.equalToSuperview().offset(18); $0.height.equalTo(16); $0.width.greaterThanOrEqualTo(16) }
        logo.snp.makeConstraints { $0.leading.equalToSuperview().offset(22); $0.centerY.equalToSuperview(); $0.width.equalTo(82); $0.height.equalTo(40) }
        profile.snp.makeConstraints { $0.trailing.equalToSuperview().inset(10); $0.centerY.equalToSuperview() }
        notification.snp.makeConstraints { $0.trailing.equalTo(profile.snp.leading); $0.centerY.equalToSuperview() }
        navigationBar.snp.makeConstraints { $0.height.equalTo(60).priority(999) }
        renderTabs(renderedState.visibleTabs)
        tabsScrollView.showsHorizontalScrollIndicator = false
        tabsScrollView.addSubview(tabs)
        tabs.snp.makeConstraints {
            $0.edges.equalTo(tabsScrollView.contentLayoutGuide).inset(UIEdgeInsets(top: 12, left: 20, bottom: 0, right: 20))
            $0.width.greaterThanOrEqualTo(tabsScrollView.frameLayoutGuide).offset(-40)
        }
        tabsScrollView.snp.makeConstraints { $0.height.equalTo(tabs.snp.height).offset(12) }
        let tabContainer = VoteUI.stack([
            tabsScrollView, BNDivider(size: .s)
        ])
        setupCategories()
        [navigationBar, tabContainer, categoryContainer, tableView].forEach(rootStack.addArrangedSubview)
        view.addSubview(rootStack)
        view.addSubview(createButton)
        view.addSubview(snackBar)
        rootStack.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(view.safeAreaLayoutGuide)
            $0.bottom.equalToSuperview()
        }
        createButton.backgroundColor = ColorPalette.gray800
        createButton.layer.cornerRadius = 30
        createButton.layer.shadowColor = ColorPalette.fromHex("#313540").cgColor
        createButton.layer.shadowOpacity = 0.2
        createButton.layer.shadowRadius = 30
        createButton.layer.shadowOffset = CGSize(width: 0, height: 6)
        createButton.snp.remakeConstraints { $0.size.equalTo(60); $0.trailing.bottom.equalTo(view.safeAreaLayoutGuide).inset(20) }
        snackBar.snp.makeConstraints { $0.centerX.equalToSuperview(); $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(90) }
    }

    private func renderTabs(_ visibleTabs: [HomeTab]) {
        tabs.arrangedSubviews.forEach { view in
            tabs.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        tabLabels.removeAll()
        tabIndicators.removeAll()
        for tab in visibleTabs {
            let label = BNText(tab.title, style: .b4m, color: ColorPalette.gray1000)
            label.setContentCompressionResistancePriority(.required, for: .horizontal)
            let indicator = UIView()
            indicator.snp.makeConstraints { $0.height.equalTo(3) }
            let button = UIControl()
            button.addSubview(label)
            button.addSubview(indicator)
            label.snp.makeConstraints { $0.top.leading.trailing.equalToSuperview() }
            indicator.snp.makeConstraints { $0.top.equalTo(label.snp.bottom).offset(9); $0.leading.equalToSuperview().offset(-4); $0.trailing.equalToSuperview().offset(4); $0.bottom.equalToSuperview() }
            button.addAction { [weak self] _ in self?.reactor.send(.selectTab(tab)) }
            tabs.addArrangedSubview(button)
            tabLabels[tab] = label
            tabIndicators[tab] = indicator
        }
        tabs.addArrangedSubview(UIView())
    }

    private func setupCategories() {
        categoryContainer.snp.makeConstraints { $0.height.equalTo(56).priority(999) }
        categoryScrollView.showsHorizontalScrollIndicator = false
        categoryScrollView.addSubview(categoryStack)
        categoryContainer.addSubview(categoryScrollView)
        categoryScrollView.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.trailing.equalToSuperview()
            $0.top.bottom.equalToSuperview().inset(10)
        }
        categoryStack.snp.makeConstraints {
            categoryLeadingConstraint = $0.leading.equalTo(categoryScrollView.contentLayoutGuide).offset(Layout.statusFilterInset).constraint
            $0.trailing.equalTo(categoryScrollView.contentLayoutGuide).inset(20)
            $0.top.bottom.equalTo(categoryScrollView.contentLayoutGuide)
            $0.height.equalTo(categoryScrollView.frameLayoutGuide)
        }
        let all = BNChip(title: "전체", state: .selected) { [weak self] in self?.reactor.send(.selectCategories([])); self?.centerCategory(nil) }
        allChip = all
        categoryStack.addArrangedSubview(all)
        for category in FeedCategory.allCases {
            let chip = BNChip(title: category.displayName) { [weak self] in
                guard let self else { return }
                var selected = reactor.currentState.selectedCategories
                if selected.contains(category) { selected.remove(category) }
                else { selected.insert(category) }
                if selected.count == FeedCategory.allCases.count { selected = [] }
                reactor.send(.selectCategories(selected))
                centerCategory(selected.isEmpty ? nil : category)
            }
            categoryChips[category] = chip
            categoryStack.addArrangedSubview(chip)
        }
        categoryContainer.addSubview(categoryFadeView)
        categoryFadeView.snp.makeConstraints {
            $0.leading.equalToSuperview().offset(20)
            $0.top.bottom.equalTo(categoryScrollView)
            $0.width.equalTo(64)
        }
        let filter = statusFilterButton
        filter.accessibilityLabel = "투표 상태 필터"
        filter.backgroundColor = ColorPalette.gray0
        filter.layer.cornerRadius = 18
        filter.layer.borderWidth = 1
        filter.layer.borderColor = ColorPalette.gray300.cgColor
        categoryContainer.addSubview(filter)
        filter.snp.remakeConstraints { $0.width.equalTo(44); $0.height.equalTo(36); $0.leading.equalToSuperview().offset(20); $0.centerY.equalToSuperview() }
    }

    private func centerCategory(_ category: FeedCategory?) {
        guard let chip = category.flatMap({ categoryChips[$0] }) ?? allChip else { return }
        let rect = chip.convert(chip.bounds, to: categoryScrollView)
        let maxOffset = max(categoryScrollView.contentSize.width - categoryScrollView.bounds.width, 0)
        categoryScrollView.setContentOffset(CGPoint(x: min(max(rect.midX - categoryScrollView.bounds.width / 2, 0), maxOffset), y: 0), animated: true)
    }

    private func presentFilter() {
        guard renderedState.selectedTab.showsStatusFilter else { return }
        VoteOptionSheet.present(on: self, title: "피드 정렬", options: HomeFilter.allCases.map { filter in
            .init(title: filter.rawValue, selected: filter == reactor.currentState.selectedFilter) { [weak self] in self?.reactor.send(.selectFilter(filter)) }
        })
    }

    private var feeds: [VoteFeedData] {
        renderedState.selectedTab != .myVotes ? renderedState.feeds : renderedState.myFeeds
    }
    private var phase: VoteLoadingPhase { renderedState.selectedTab != .myVotes ? renderedState.feedPhase : renderedState.myFeedPhase }

    private func render(_ state: HomeState) {
        let previousState = renderedState
        let previousFeeds = feeds
        let previousPhase = phase
        let chromeChanged = renderedState.showsChrome != state.showsChrome
        renderedState = state
        if chromeChanged {
            setChromeVisible(state.showsChrome, duration: chromeAnimationDuration)
            chromeAnimationDuration = Self.defaultChromeAnimationDuration
        }
        if previousState.visibleTabs != state.visibleTabs {
            renderTabs(state.visibleTabs)
        }
        badge.text = state.notificationCount > 99 ? "99+" : "\(state.notificationCount)"
        badge.isHidden = state.notificationCount == 0
        tabLabels.forEach { tab, label in label.apply(style: tab == state.selectedTab ? .t3b : .b4m, color: ColorPalette.gray1000) }
        tabIndicators.forEach { tab, indicator in indicator.backgroundColor = tab == state.selectedTab ? ColorPalette.gray1000 : .clear }
        allChip?.update(state: state.selectedCategories.isEmpty ? .selected : .unselected)
        categoryChips.forEach { category, chip in chip.update(state: state.selectedCategories.contains(category) ? .selected : .unselected) }
        categoryContainer.isHidden = !state.showsChrome || phase == .error || !state.selectedTab.showsCategoryFilters
        statusFilterButton.isHidden = !state.selectedTab.showsStatusFilter
        categoryFadeView.isHidden = !state.selectedTab.showsStatusFilter
        categoryLeadingConstraint?.update(offset: state.selectedTab.showsStatusFilter ? Layout.statusFilterInset : 0)
        if previousState.selectedTab != state.selectedTab || previousState.visibleTabs != state.visibleTabs {
            view.layoutIfNeeded()
            if let button = tabLabels[state.selectedTab]?.superview {
                tabsScrollView.scrollRectToVisible(button.convert(button.bounds, to: tabsScrollView), animated: true)
            }
        }
        createButton.isHidden = (phase == .success && feeds.isEmpty) || phase == .empty
        updateHeader()
        let canAppendRows = previousState.selectedTab == state.selectedTab &&
            previousState.selectedFilter == state.selectedFilter &&
            previousState.selectedCategories == state.selectedCategories &&
            previousPhase == .success && phase == .success &&
            previousState.isLoadingMore && !previousFeeds.isEmpty &&
            feeds.count > previousFeeds.count &&
            feeds.prefix(previousFeeds.count).elementsEqual(previousFeeds)
        if canAppendRows {
            let indexPaths = (previousFeeds.count..<feeds.count).map { IndexPath(row: $0, section: 0) }
            UIView.performWithoutAnimation {
                tableView.beginUpdates()
                // The previous last row now needs a divider before the appended rows.
                let previousLastIndexPath = IndexPath(row: previousFeeds.count - 1, section: 0)
                if let cell = tableView.cellForRow(at: previousLastIndexPath) as? VoteFeedTableCell {
                    let feed = feeds[previousLastIndexPath.row]
                    cell.feedView.setConfiguration(.init(data: feed,
                                                         showDivider: true, delegate: self))
                }
                tableView.insertRows(at: indexPaths, with: .none)
                tableView.endUpdates()
            }
        } else if previousState.selectedTab != state.selectedTab || previousPhase != phase || previousFeeds.map(\.id) != feeds.map(\.id) {
            tableView.reloadData()
        } else if previousFeeds != feeds {
            for indexPath in tableView.indexPathsForVisibleRows ?? [] {
                guard feeds.indices.contains(indexPath.row), let cell = tableView.cellForRow(at: indexPath) as? VoteFeedTableCell else { continue }
                let feed = feeds[indexPath.row]
                cell.feedView.setConfiguration(.init(data: feed,
                                                     showDivider: indexPath.row < feeds.count - 1, delegate: self))
            }
            let previewHeightChanged = zip(previousFeeds, feeds).contains { ($0.latestComment == nil) != ($1.latestComment == nil) }
            if previewHeightChanged {
                UIView.performWithoutAnimation { tableView.beginUpdates(); tableView.endUpdates() }
            }
        }
        if state.isLoadingMore && state.selectedTab != .myVotes {
            let indicator = UIActivityIndicatorView(style: .medium)
            indicator.frame.size.height = 60
            indicator.startAnimating()
            tableView.tableFooterView = indicator
        } else { tableView.tableFooterView = nil }
        if lastSnackBarEventID != state.snackBarEvent.id, let item = state.snackBarEvent.item {
            lastSnackBarEventID = state.snackBarEvent.id
            snackBarManager.addItem(item)
        }
    }

    private func updateHeader() {
        let signature = "\(renderedState.selectedTab)-\(phase)-\(feeds.isEmpty)-\(renderedState.showBanner)"
        guard signature != headerSignature else { return }
        headerSignature = signature
        let stack = VoteUI.stack()
        if phase == .loading {
            let indicator = UIActivityIndicatorView(style: .medium)
            indicator.startAnimating()
            stack.addArrangedSubview(VoteUI.inset(indicator, UIEdgeInsets(top: 100, left: 0, bottom: 0, right: 0)))
        } else if phase == .error {
            let error = VoteUI.empty(image: .errorImage, title: "내용을 불러오지 못했어요")
            error.setCustomSpacing(20, after: error.arrangedSubviews[1])
            error.addArrangedSubview(BNButton(text: "새로고침", type: .secondarySmall, state: .enabled, width: 69) { [weak self] in
                self?.reactor.send(.retry)
            })
            stack.addArrangedSubview(VoteUI.inset(error, UIEdgeInsets(top: 140, left: 20, bottom: 0, right: 20)))
        } else if feeds.isEmpty {
            let empty = VoteUI.empty(image: .categoryEmptyImage, title: "첫번째 투표를 올려보세요!", imageSize: 240)
            if let imageView = empty.arrangedSubviews.first,
               let image = BNImage.image(.categoryEmptyImage), image.size.width > 0 {
                imageView.snp.remakeConstraints {
                    $0.width.equalTo(240)
                    $0.height.equalTo(240 * image.size.height / image.size.width)
                }
            }
            empty.setCustomSpacing(10, after: empty.arrangedSubviews[0])
            empty.setCustomSpacing(20, after: empty.arrangedSubviews[1])
            empty.addArrangedSubview(BNButton(text: "투표 등록하기", type: .secondarySmall, state: .enabled) { [weak self] in self?.reactor.send(.didTapCreateVote) })
            stack.addArrangedSubview(VoteUI.inset(empty, UIEdgeInsets(top: 90, left: 20, bottom: 0, right: 20)))
        }
        tableView.tableHeaderView = stack
        resizeHeader()
    }

    private func resizeHeader() {
        guard let header = tableView.tableHeaderView, tableView.bounds.width > 0 else { return }
        let height = header.systemLayoutSizeFitting(CGSize(width: tableView.bounds.width, height: 0), withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel).height
        if header.frame.size != CGSize(width: tableView.bounds.width, height: height) {
            header.frame.size = CGSize(width: tableView.bounds.width, height: height)
            tableView.tableHeaderView = header
        }
    }

    private func setChromeVisible(_ visible: Bool, duration: Double) {
        UIView.animate(withDuration: duration, delay: 0, options: .curveEaseInOut) {
            self.navigationBar.isHidden = !visible
            self.categoryContainer.isHidden = !visible || self.phase == .error || !self.renderedState.selectedTab.showsCategoryFilters
            self.view.layoutIfNeeded()
        }
    }

    private func presentCreateNudgeIfNeeded() {
        guard reactor.canPresentCreateNudge, renderedState.selectedTab.showsCreateNudge,
              phase == .success, feeds.count > Self.nudgeAnchorRow,
              tableView.isDragging || tableView.isDecelerating,
              tableView.contentOffset.y >= tableView.rectForRow(at: IndexPath(row: Self.nudgeAnchorRow, section: 0)).maxY,
              presentedViewController == nil, navigationController?.topViewController === self else { return }
        let content = VoteUI.stack(spacing: 26)
        content.isLayoutMarginsRelativeArrangement = true
        content.layoutMargins = UIEdgeInsets(top: 8, left: 18, bottom: 16, right: 18)
        let illustration = BNImageView(.feedCreateNudge)
        let title = BNText("살까말까 고민되는 상품이 있으신가요?", style: .t1b, color: ColorPalette.gray950)
        let subtitle = BNText("고민 중인 아이템이 있다면 등록해보세요!", style: .b4m, color: ColorPalette.gray700)
        title.textAlignment = .center
        subtitle.textAlignment = .center
        let message = VoteUI.stack([title, subtitle], spacing: 8)
        illustration.snp.makeConstraints { $0.height.equalTo(142) }
        let body = VoteUI.stack([message, illustration], spacing: 2)
        content.addArrangedSubview(body)
        weak var sheet: BNBottomSheetViewController?
        let button = BNButton(text: "투표 등록", type: .primary, state: .enabled) { [weak self] in
            sheet?.dismissSheet { self?.reactor.send(.didTapCreateVote) }
        }
        content.addArrangedSubview(button)
        let controller = BNBottomSheetViewController(handleBottomSpacing: 26, contentView: content)
        sheet = controller
        if controller.show(on: self) { reactor.send(.createNudgePresented) }
    }

    private func startSession() {
        guard sessionStart == nil else { return }
        sessionStart = Date()
        reactor.send(.feedViewed(tableView.indexPathsForVisibleRows?.map(\.row).min() ?? 0))
    }

    private func stopSession() {
        guard let start = sessionStart else { return }
        sessionStart = nil
        reactor.send(.feedExited(Float(Date().timeIntervalSince(start)), lastVisibleIndex))
    }
}

// MARK: - HomeBannerViewDelegate
extension HomeViewController: HomeBannerViewDelegate {
    func didTapBannerClose() {
        reactor.send(.closeBanner)
    }

    func didTapBanner() {
        reactor.send(.didTapCreateVote)
    }
}

// MARK: - UITableViewDataSource, UITableViewDelegate
extension HomeViewController: UITableViewDataSource, UITableViewDelegate {
    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        phase == .success ? feeds.count : 0
    }
    
    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        guard let cell = tableView.dequeueReusableCell(withIdentifier: VoteFeedTableCell.reuseIdentifier, for: indexPath) as? VoteFeedTableCell else { return UITableViewCell() }
        let feed = feeds[indexPath.row]
        cell.feedView.setConfiguration(.init(data: feed, showDivider: indexPath.row < feeds.count - 1, delegate: self))
        return cell
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: false)
        guard feeds.indices.contains(indexPath.row), let id = Int(feeds[indexPath.row].id) else { return }
        reactor.send(.didTapComments(id, focusInput: false))
    }

    public func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        lastVisibleIndex = max(tableView.indexPathsForVisibleRows?.map(\.row).max() ?? 0, indexPath.row)
        if renderedState.selectedTab != .myVotes, feeds.indices.contains(indexPath.row) {
            reactor.send(.loadMore(feeds[indexPath.row].id))
        }
    }

    public func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        previousTranslation = 0
        previousSampleTime = Date()
    }
    
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        presentCreateNudgeIfNeeded()
        lastVisibleIndex = tableView.indexPathsForVisibleRows?.map(\.row).max() ?? lastVisibleIndex
        guard scrollView.isDragging else { return }
        let translation = scrollView.panGestureRecognizer.translation(in: scrollView).y
        let now = Date()
        defer { previousTranslation = translation; previousSampleTime = now }
        guard abs(translation) >= 50 else { return }
        let delta = abs(translation - previousTranslation)
        let interval = now.timeIntervalSince(previousSampleTime)
        let travel: CGFloat = phase == .error ? 72 : 136
        let duration = delta > 0 && interval > 0 ? Double(travel / delta) * interval : Self.defaultChromeAnimationDuration
        guard reactor.currentState.showsChrome != (translation > 0) else { return }
        chromeAnimationDuration = duration
        reactor.send(.setChromeVisible(translation > 0))
    }
}

extension HomeViewController: BNSnackBarDelegate {
    public func snackBar(_ snackBar: BNSnackBar, didTapAction id: Int) {
        snackBarManager.dismissCurrent()
        reactor.send(.didTapComments(id, focusInput: true))
    }
}


extension HomeViewController: VoteFeedViewDelegate {
    func feedView(_ view: VoteFeedView, didReceive event: VoteFeedEvent, feed: VoteFeedData) {
        presentFeedEvent(event, feed: feed, source: view) { [weak self] event in
            switch event {
            case .delete: self?.reactor.send(.deleteFeed(feed.id))
            case .report: self?.reactor.send(.reportFeed(feed.id))
            case .block: self?.reactor.send(.blockUser(feed.userId, feed.userName))
            case .vote(let id): self?.reactor.send(.vote(feed.id, id))
            case .comments:
                if let id = Int(feed.id) { self?.reactor.send(.didTapComments(id, focusInput: false)) }
            case .copiedLink: self?.reactor.send(.didCopyShareLink)
            default: break
            }
        }
    }
}

/// Keeps the filter area opaque while categories fade beneath its trailing edge.
private final class HomeCategoryFadeView: UIView {
    private let solidLayer = CALayer()
    private let gradientLayer = CAGradientLayer()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        solidLayer.backgroundColor = ColorPalette.gray0.cgColor
        gradientLayer.colors = [
            ColorPalette.gray0.withAlphaComponent(0.0001).cgColor,
            ColorPalette.gray0.withAlphaComponent(0.74).cgColor,
            ColorPalette.gray0.cgColor,
            ColorPalette.gray0.cgColor
        ]
        gradientLayer.locations = [0.1848, 0.346, 0.5, 1]
        gradientLayer.startPoint = CGPoint(x: 1, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 0, y: 0.5)
        layer.addSublayer(solidLayer)
        layer.addSublayer(gradientLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        solidLayer.frame = CGRect(x: 0, y: 0, width: 28, height: bounds.height)
        gradientLayer.frame = CGRect(x: 28, y: 0, width: max(0, bounds.width - 28), height: bounds.height)
        CATransaction.commit()
    }
}
