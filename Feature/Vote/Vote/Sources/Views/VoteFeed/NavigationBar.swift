//
//  NavigationBar.swift
//  Vote
//
//  Created by 이조은 on 2/11/26.
//

import SwiftUI
import DesignSystem

struct NavigationBar: View {
    let notificationCount: Int
    let onNotificationTap: () -> Void
    let onProfileTap: () -> Void
    
    init(
        notificationCount: Int = 0,
        onNotificationTap: @escaping () -> Void,
        onProfileTap: @escaping () -> Void
    ) {
        self.notificationCount = notificationCount
        self.onNotificationTap = onNotificationTap
        self.onProfileTap = onProfileTap
    }

    var body: some View {
        HStack {
            BNImage(.logo)
                .resizable()
                .scaledToFit()
                .frame(width: 82)
                .padding(.leading, 2)

            Spacer()

            HStack(spacing: 0) {
                Button {
                    onNotificationTap()
                } label: {
                    BNImage(.notification_fill)
                        .resizable()
                        .frame(width: 20, height: 20)
                        .foregroundColor(ColorPalette.gray500)
                        .padding(10)
                }
                .overlay(alignment: .bottomLeading) {
                    if notificationCount > 0 {
                        NotificationBadge(count: notificationCount)
                            .offset(x: 18, y: -20)
                    }
                }

                Button {
                    onProfileTap()
                } label: {
                    BNImage(.my)
                        .resizable()
                        .frame(width: 20, height: 20)
                        .foregroundColor(ColorPalette.gray500)
                        .padding(10)
                }
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
    }
}
