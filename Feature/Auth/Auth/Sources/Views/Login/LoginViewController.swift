//
//  LoginViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import Combine
import CombineReactor
import Core
import DesignSystem
import SnapKit
import UIKit

public final class LoginViewController: UIViewController, ReactorView {
    public let reactor: LoginReactor
    public var cancellables = Set<AnyCancellable>()

    // MARK: - View Object
    private let scrollView = UIScrollView()
    private let contentStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.alignment = .center
        view.spacing = 0
        return view
    }()
    
    private let backgroundImageView = BNImageView(.login_background)
    private let titleLabel = {
        let view = BNText(
            "현명한 소비를 위한\n집단지성 비교 방법",
            style: .h1sb,
            color: ColorPalette.gray950
        )
        view.textAlignment = .center
        return view
    }()
    
    private let buttonStackView = {
        let view = UIStackView()
        view.axis = .vertical
        view.spacing = 12
        return view
    }()
    
    private let policyTextView = {
        let view = UITextView()
        view.backgroundColor = .clear
        view.isEditable = false
        view.isScrollEnabled = false
        view.textAlignment = .center
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.linkTextAttributes = [
            .foregroundColor: ColorPalette.gray600,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ]
        return view
    }()
    
    private let snackBar = BNSnackBar(item: BNSnackBarItem(text: ""))
    private let loadingView = BNLoadingView()
    private let snackBarManager = BNSnackBarManager()
    private var lastSnackBarEventId = 0

    // MARK: - Life Cycle
    public init(reactor: LoginReactor) {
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
    }

    public func bind(reactor: LoginReactor) {
        reactor.state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.render(state)
            }
            .store(in: &cancellables)
    }
}

private extension LoginViewController {
    func setupUI() {
        view.backgroundColor = ColorPalette.gray0
        snackBar.bind(to: snackBarManager)

        LoginType.allCases.forEach { type in
            buttonStackView.addArrangedSubview(loginButton(type: type))
        }

        policyTextView.attributedText = policyAttributedText()
        policyTextView.delegate = self

        view.addSubview(scrollView)
        scrollView.addSubview(contentStackView)
        contentStackView.addArrangedSubview(backgroundImageView)
        contentStackView.addArrangedSubview(titleLabel)
        contentStackView.addArrangedSubview(buttonStackView)
        contentStackView.addArrangedSubview(policyTextView)
        view.addSubview(snackBar)
        view.addSubview(loadingView)

        scrollView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }

        contentStackView.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(scrollView.contentLayoutGuide)
            $0.bottom.equalTo(scrollView.contentLayoutGuide).inset(40)
            $0.width.equalTo(scrollView.frameLayoutGuide)
        }

        backgroundImageView.snp.makeConstraints {
            $0.width.equalToSuperview()
            if let image = backgroundImageView.image, image.size.width > 0 {
                $0.height.equalTo(backgroundImageView.snp.width)
                    .multipliedBy(image.size.height / image.size.width)
            }
        }

        titleLabel.snp.makeConstraints {
            $0.width.equalToSuperview().offset(-40)
        }
        contentStackView.setCustomSpacing(30, after: backgroundImageView)
        contentStackView.setCustomSpacing(60, after: titleLabel)

        buttonStackView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(20)
        }
        contentStackView.setCustomSpacing(18, after: buttonStackView)

        policyTextView.snp.makeConstraints {
            $0.leading.trailing.equalToSuperview().inset(20)
        }

        snackBar.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.bottom.equalTo(view.safeAreaLayoutGuide).inset(16)
        }

        loadingView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
    }

    func loginButton(type: LoginType) -> UIControl {
        let button = {
            let view = UIControl()
            view.backgroundColor = type.uiBackgroundColor
            view.layer.cornerRadius = 10
            view.layer.borderWidth = 1
            view.layer.borderColor = type.uiBorderColor.cgColor
            return view
        }()

        let contentStack = {
            let view = UIStackView()
            view.axis = .horizontal
            view.alignment = .center
            view.spacing = 10
            view.isUserInteractionEnabled = false
            return view
        }()

        contentStack.addArrangedSubview(
            BNImageView(
                type.uiLogo,
                size: BNImageSize(36),
                contentMode: .scaleAspectFit
            )
        )
        contentStack.addArrangedSubview(
            BNText(type.title, style: .b3m, color: type.uiFontColor)
        )

        button.addSubview(contentStack)
        button.snp.makeConstraints {
            $0.height.equalTo(52)
        }
        contentStack.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
        button.addAction { [weak self] _ in
            self?.reactor.send(.didTapLogin(type))
        }
        return button
    }

    func policyAttributedText() -> NSAttributedString {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center

        let text = NSMutableAttributedString(
            string: "가입을 진행하시면 서비스약관 및 개인정보처리방침에\n동의 하시는 것으로 간주합니다.",
            attributes: [
                .font: BNFont.uiFont(.c2m),
                .foregroundColor: ColorPalette.gray600,
                .paragraphStyle: paragraphStyle
            ]
        )

        applyLink(
            to: text,
            target: "서비스약관",
            urlString: Constants.getValue(with: .serviceTermsURL)
        )
        applyLink(
            to: text,
            target: "개인정보처리방침",
            urlString: Constants.getValue(with: .privacyPolicyURL)
        )

        return text
    }

    func applyLink(
        to text: NSMutableAttributedString,
        target: String,
        urlString: String
    ) {
        let range = (text.string as NSString).range(of: target)
        guard range.location != NSNotFound,
              let url = URL(string: urlString) else {
            return
        }
        text.addAttributes(
            [
                .link: url,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ],
            range: range
        )
    }

    func render(_ state: LoginState) {
        loadingView.isLoading = state.isLoading
        presentWebViewIfNeeded(state.webURL)
        presentSnackBarIfNeeded(state.snackBarEvent)
    }

    func presentWebViewIfNeeded(_ url: URL?) {
        if let url,
           presentedViewController == nil {
            let title = PolicyMenu.allCases.first(where: { $0.url == url })?.title ?? "약관 및 정책"
            let viewController = AuthWebViewController()
            viewController.setConfiguration(.init(
                url: url,
                title: title,
                delegate: self
            ))
            present(BNNavigationController(rootViewController: viewController), animated: true)
            return
        }

        if url == nil,
           let navigationController = presentedViewController as? UINavigationController,
           navigationController.topViewController is AuthWebViewController {
            dismiss(animated: true)
        }
    }

    func presentSnackBarIfNeeded(_ event: LoginSnackBarEvent) {
        guard lastSnackBarEventId != event.id,
              let item = event.item else {
            return
        }

        lastSnackBarEventId = event.id
        snackBarManager.addItem(item)
    }
}

// MARK: - UITextViewDelegate
extension LoginViewController: UITextViewDelegate {
    public func textView(
        _ textView: UITextView,
        shouldInteractWith URL: URL,
        in characterRange: NSRange,
        interaction: UITextItemInteraction
    ) -> Bool {
        reactor.send(.didTapPolicyURL(URL))
        return false
    }
}

private extension LoginType {
    var uiBackgroundColor: UIColor {
        switch self {
        case .google:
            return ColorPalette.google
        case .apple:
            return ColorPalette.apple
        case .kakao:
            return ColorPalette.kakao
        }
    }

    var uiBorderColor: UIColor {
        switch self {
        case .google:
            return ColorPalette.gray300
        case .apple:
            return ColorPalette.apple
        case .kakao:
            return ColorPalette.kakao
        }
    }

    var uiLogo: BNImageAsset {
        switch self {
        case .google:
            return .google_logo
        case .apple:
            return .apple_logo
        case .kakao:
            return .kakao_logo
        }
    }

    var uiFontColor: UIColor {
        switch self {
        case .google:
            return ColorPalette.gray1000
        case .apple:
            return ColorPalette.gray0
        case .kakao:
            return ColorPalette.gray1000
        }
    }
}

// MARK: - AuthWebViewControllerDelegate
extension LoginViewController: AuthWebViewControllerDelegate {
    func didDismissWebView() {
        reactor.send(.didDismissWebView)
    }
}
