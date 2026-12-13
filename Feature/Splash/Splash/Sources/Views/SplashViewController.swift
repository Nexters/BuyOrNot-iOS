//
//  SplashViewController.swift
//  Splash
//
//  Created by 문종식 on 2026/09/25.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import SnapKit
import UIKit

public final class SplashViewController: UIViewController, ReactorView, BNAlertPresentable {
    public let reactor: SplashReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let contentStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.alignment = .center
        view.spacing = 20
        return view
    }()
    
    private let lottieView = BNLottie(
        asset: .splash,
        size: CGSize(width: 152, height: 152)
    )
    
    private let logoImageView = BNImageView(.logo)

    // MARK: - Life Cycle
    public init(reactor: SplashReactor) {
        self.reactor = reactor
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        bind(reactor: reactor)
        reactor.send(.viewDidLoad)
    }

    public func bind(reactor: SplashReactor) {
        reactor.state
            .map(\.alert)
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] alert in
                self?.render(alert)
            }
            .store(in: &cancellables)

        reactor.state
            .map(\.appStoreURL)
            .removeDuplicates()
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] url in
                self?.openAppStore(url)
            }
            .store(in: &cancellables)
    }
}

private extension SplashViewController {
    func setupUI() {
        view.backgroundColor = .systemBackground

        view.addSubview(contentStackView)
        contentStackView.addArrangedSubview(lottieView)
        contentStackView.addArrangedSubview(logoImageView)

        logoImageView.snp.makeConstraints {
            $0.height.equalTo(40)
            $0.width.lessThanOrEqualTo(view.safeAreaLayoutGuide).offset(-40)
        }

        contentStackView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }

    func render(_ alert: AlertConfig<SplashAction>?) {
        guard let alert else { return }
        showAlert(config: alert) { [weak self] action in
            self?.reactor.send(action)
        }
    }

    func openAppStore(_ url: URL) {
        guard UIApplication.shared.canOpenURL(url) else {
            reactor.send(.didFinishOpeningAppStore)
            return
        }
        UIApplication.shared.open(url, options: [:]) { [weak self] _ in
            self?.reactor.send(.didFinishOpeningAppStore)
        }
    }

}
