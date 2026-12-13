//
//  ReactorDI.swift
//  App
//
//  Created by 문종식 on 1/18/26.
//

import Swinject
import Auth
import Splash
import Domain
import Vote
import Core
import SharedStore

extension DIContainer {
    func registerReactors(_ container: Container) {
        container.register(NotificationStoreType.self) { resolver in
            let notificationRepository: NotificationRepository = resolver.resolve()
            return NotificationStore(
                notificationRepository: notificationRepository
            )
        }
        .inObjectScope(.container)

        container.register(LoginReactor.self) { (resolver: Resolver, argument: LoginReactor.Argument) in
            let authRepository: AuthRepository = resolver.resolve()
            let tokenRepository: TokenRepository = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            return LoginReactor(
                authRepository: authRepository,
                tokenRepository: tokenRepository,
                userRepository: userRepository,
                argument: argument
            )
        }
        

        container.register(AppReactor.self) { resolver in
            let userRepository: UserRepository = resolver.resolve()
            let notificationStore: NotificationStoreType = resolver.resolve()
            return AppReactor(
                userRepository: userRepository,
                notificationStore: notificationStore
            )
        }
        
        
        
        

        container.register(MyPageReactor.self) { (resolver: Resolver, argument: MyPageReactor.Argument) in
            let userRepository: UserRepository = resolver.resolve()
            return MyPageReactor(userRepository: userRepository, argument: argument)
        }

        container.register(AccountSettingReactor.self) { (resolver: Resolver, argument: AccountSettingReactor.Argument) in
            let authRepository: AuthRepository = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            let tokenRepository: TokenRepository = resolver.resolve()
            return AccountSettingReactor(
                authRepository: authRepository,
                userRepository: userRepository,
                tokenRepository: tokenRepository,
                argument: argument
            )
        }

        container.register(DeleteAccountReactor.self) { (resolver: Resolver, argument: DeleteAccountReactor.Argument) in
            let userRepository: UserRepository = resolver.resolve()
            let tokenRepository: TokenRepository = resolver.resolve()
            return DeleteAccountReactor(
                userRepository: userRepository,
                tokenRepository: tokenRepository,
                argument: argument
            )
        }

        container.register(BlockedAccountsReactor.self) { resolver in
            let userRepository: UserRepository = resolver.resolve()
            return BlockedAccountsReactor(userRepository: userRepository)
        }

        container.register(PolicyReactor.self) { _ in
            PolicyReactor()
        }

        container.register(SplashReactor.self) { (resolver: Resolver, argument: SplashReactor.Argument) in
            let tokenRepository: TokenRepository = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            let appUpdateRepository: AppUpdateRepository = resolver.resolve()
            return SplashReactor(
                tokenRepository: tokenRepository,
                userRepository: userRepository,
                appUpdateRepository: appUpdateRepository,
                argument: argument
            )
        }

        container.register(HomeReactor.self) { (resolver: Resolver, argument: HomeReactor.Argument) in
            let homeTabConfigRepository: HomeTabConfigRepository = resolver.resolve()
            let feedRepository: FeedRepository = resolver.resolve()
            let notificationStore: NotificationStoreType = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            let reportFeedRepository: ReportFeedRepository = resolver.resolve()
            let analytics: AnalyticsTracking = resolver.resolve()
            return HomeReactor(
                feedRepository: feedRepository,
                notificationStore: notificationStore,
                userRepository: userRepository,
                reportFeedRepository: reportFeedRepository,
                analytics: analytics,
                homeTabConfigRepository: homeTabConfigRepository,
                argument: argument
            )
        }

        container.register(CreateVoteReactor.self) { (resolver: Resolver, argument: CreateVoteReactor.Argument) in
            let uploadsRepository: UploadsRepository = resolver.resolve()
            let feedRepository: FeedRepository = resolver.resolve()
            let pendingVoteCreateInfoRepository: PendingVoteCreateInfoRepository = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            let analytics: AnalyticsTracking = resolver.resolve()
            return CreateVoteReactor(
                uploadsRepository: uploadsRepository,
                feedRepository: feedRepository,
                pendingVoteCreateInfoRepository: pendingVoteCreateInfoRepository,
                userRepository: userRepository,
                analytics: analytics,
                argument: argument
            )
        }

        container.register(NotificationReactor.self) { (resolver: Resolver, argument: NotificationReactor.Argument) in
            let notificationStore: NotificationStoreType = resolver.resolve()
            return NotificationReactor(notificationStore: notificationStore, argument: argument)
        }

        container.register(FeedDetailReactor.self) { (resolver: Resolver, argument: FeedDetailReactor.Argument) in
            let feedRepository: FeedRepository = resolver.resolve()
            let userRepository: UserRepository = resolver.resolve()
            let commentRepository: CommentRepository = resolver.resolve()
            return FeedDetailReactor(feedRepository: feedRepository, userRepository: userRepository, commentRepository: commentRepository, argument: argument)
        }

    }
}
