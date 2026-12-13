//
//  SceneDelegate.swift
//  App
//
//  Created by 문종식 on 2026/09/25.
//

import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    private let container = DIContainer()
    private weak var appViewController: AppViewController?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else {
            return
        }

        let reactor: AppReactor = container.resolve()
        let appViewController = AppViewController(
            reactor: reactor,
            container: container
        )
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = appViewController
        window.makeKeyAndVisible()

        self.window = window
        self.appViewController = appViewController

        handleConnectionOptions(connectionOptions)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        appViewController?.sceneDidBecomeActive()
    }

    func scene(
        _ scene: UIScene,
        openURLContexts URLContexts: Set<UIOpenURLContext>
    ) {
        URLContexts
            .map(\.url)
            .forEach { appViewController?.open(url: $0) }
    }

    func scene(
        _ scene: UIScene,
        continue userActivity: NSUserActivity
    ) {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb,
              let url = userActivity.webpageURL else {
            return
        }
        appViewController?.open(url: url)
    }
}

private extension SceneDelegate {
    func handleConnectionOptions(_ connectionOptions: UIScene.ConnectionOptions) {
        connectionOptions.urlContexts
            .map(\.url)
            .forEach { appViewController?.open(url: $0) }

        connectionOptions.userActivities
            .filter { $0.activityType == NSUserActivityTypeBrowsingWeb }
            .compactMap(\.webpageURL)
            .forEach { appViewController?.open(url: $0) }

        if let notificationResponse = connectionOptions.notificationResponse {
            NotificationCenter.default.post(
                name: .didTapRemotePushPayload,
                object: nil,
                userInfo: notificationResponse.notification.request.content.userInfo
            )
        }
    }
}
