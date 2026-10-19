//
//  AuthProfileImageView.swift
//  Auth
//
//  Created by 문종식 on 2026/10/03.
//

import DesignSystem
import Kingfisher
import SnapKit
import UIKit

final class AuthProfileImageView: UIView {
    private let imageView = {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        return view
    }()
    private let placeholderView = BNImageView(.camera, tintColor: ColorPalette.gray500, size: BNImageSize(20))
    private let placeholderLayer = CAShapeLayer()
    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private var representedURL: URL?

    init() {
        super.init(frame: .zero)
        setupUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        placeholderLayer.fillColor = ColorPalette.gray100.cgColor
        placeholderLayer.strokeColor = ColorPalette.gray300.cgColor
        placeholderLayer.lineWidth = 1.3
        layer.addSublayer(placeholderLayer)
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 21
        activityIndicator.hidesWhenStopped = true
        snp.makeConstraints {
            $0.size.equalTo(42)
        }
        [imageView, placeholderView, activityIndicator].forEach(addSubview)
        imageView.snp.makeConstraints {
            $0.edges.equalToSuperview()
        }
        placeholderView.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
        activityIndicator.snp.makeConstraints {
            $0.center.equalToSuperview()
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        placeholderLayer.frame = bounds
        placeholderLayer.path = UIBezierPath(ovalIn: bounds).cgPath
    }

    func update(urlString: String) {
        representedURL = nil
        imageView.kf.cancelDownloadTask()
        imageView.image = nil
        activityIndicator.stopAnimating()
        placeholderLayer.isHidden = false
        placeholderView.isHidden = !urlString.isEmpty
        clipsToBounds = !urlString.isEmpty
        guard !urlString.isEmpty, let url = URL(string: urlString) else { return }
        representedURL = url
        activityIndicator.startAnimating()
        imageView.kf.setImage(with: url) { [weak self] result in
            guard let self, representedURL == url else { return }
            activityIndicator.stopAnimating()
            if case .success = result {
                placeholderLayer.isHidden = true
            }
        }
    }
}
