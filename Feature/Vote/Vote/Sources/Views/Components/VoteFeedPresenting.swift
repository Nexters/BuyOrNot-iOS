//
//  VoteFeedPresenting.swift
//  Vote
//
//  Created by 문종식 on 2026/10/06.
//

import Core
import DesignSystem
import SafariServices
import UIKit

protocol VoteFeedPresenting: BNAlertPresentable where Self: UIViewController {}

extension VoteFeedPresenting {
    func presentFeedEvent(_ event: VoteFeedEvent, feed: VoteFeedData, source: UIView, action: @escaping (VoteFeedEvent) -> Void) {
        switch event {
        case .share:
            var components = URLComponents()
            components.scheme = "https"
            components.host = "buy-or-not.com"
            components.path = "/feed/\(feed.id)"
            guard let url = components.url else { return }
            let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            controller.sheetPresentationController?.detents = [.medium(), .large()]
            controller.popoverPresentationController?.sourceView = source
            controller.popoverPresentationController?.sourceRect = source.bounds
            controller.completionWithItemsHandler = { type, completed, _, _ in
                guard completed, type == .copyToPasteboard else { return }
                DispatchQueue.main.async { action(.copiedLink) }
            }
            present(controller, animated: true)
        case .block:
            showAlert(config: AlertConfig<VoteFeedEvent>(
                title: "\(feed.userName)님을 차단하시겠어요?",
                message: "차단한 사용자의 게시글은 더 이상 보이지 않아요.",
                buttons: [.cancel, AlertButtonConfig(text: "차단하기", role: .primary, action: .block)]
            ), onAction: action)
        case .link(let url): present(SFSafariViewController(url: url), animated: true)
        case .images(let urls, let index):
            let controller = FullScreenImageViewController(reactor: FullScreenImageReactor(imageURLs: urls, initialIndex: index))
            if let navigationController { navigationController.pushViewController(controller, animated: true) }
            else { controller.modalPresentationStyle = .fullScreen; present(controller, animated: true) }
        default: action(event)
        }
    }
}
