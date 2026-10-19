//
//  AuthWebViewController.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import SnapKit
import UIKit

protocol AuthWebViewControllerDelegate: AnyObject {
    func didDismissWebView()
}

final class AuthWebViewController: UIViewController, UIAdaptivePresentationControllerDelegate {
    weak var delegate: AuthWebViewControllerDelegate?
    
    // MARK: - View Object
    private let webView = BNWebView()

    // MARK: - Life Cycle
    init() {
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    // MARK: - UIAdaptivePresentationControllerDelegate
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        delegate?.didDismissWebView()
    }

    private func setupUI() {
        navigationController?.presentationController?.delegate = self
        view.backgroundColor = ColorPalette.gray0
        let closeButton = UIBarButtonItem(
            image: BNImage.image(.close)?.withRenderingMode(.alwaysTemplate),
            primaryAction: UIAction { [weak self] _ in
                guard let self else { return }
                dismiss(animated: true) { [weak self] in
                    self?.delegate?.didDismissWebView()
                }
            }
        )
        closeButton.tintColor = ColorPalette.gray950
        navigationItem.leftBarButtonItem = closeButton
        view.addSubview(webView)
        webView.snp.makeConstraints {
            $0.top.equalTo(view.safeAreaLayoutGuide)
            $0.leading.trailing.bottom.equalToSuperview()
        }
    }
}

extension AuthWebViewController {
    func setConfiguration(_ configuration: Configuration) {
        navigationItem.title = configuration.title
        delegate = configuration.delegate
        webView.load(URLRequest(url: configuration.url))
    }

    struct Configuration {
        let url: URL
        let title: String
        let delegate: AuthWebViewControllerDelegate?

        init(url: URL, title: String, delegate: AuthWebViewControllerDelegate? = nil) {
            self.url = url
            self.title = title
            self.delegate = delegate
        }
    }
}
