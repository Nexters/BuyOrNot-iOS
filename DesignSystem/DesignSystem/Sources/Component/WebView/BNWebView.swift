//
//  WebView.swift
//  DesignSystem
//
//  Created by 문종식 on 2026/09/28.
//

import UIKit
import WebKit

public final class BNWebView: WKWebView {
    private let initialURL: URL?

    public init() {
        self.initialURL = nil
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
    }

    public init(urlString: String) {
        self.initialURL = URL(string: urlString)
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        setupUI()
    }

    public init(url: URL) {
        self.initialURL = url
        super.init(frame: .zero, configuration: WKWebViewConfiguration())
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        guard let initialURL else { return }
        load(URLRequest(url: initialURL))
    }
}
